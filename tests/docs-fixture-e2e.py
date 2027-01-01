"""Exercise docs orchestration policy and a Pages merge artifact fixture."""

from pathlib import Path
import re
import tarfile
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / ".github/workflows/app.yml").read_text()
PACKAGE = (ROOT / ".github/workflows/package.yml").read_text()
CONTAINER = (ROOT / ".github/workflows/container.yml").read_text()
DOCS = (ROOT / ".github/workflows/docs.yml").read_text()


def job_section(workflow, name):
    start = re.search(rf"^  {re.escape(name)}:\n", workflow, re.M).start()
    end_match = re.search(r"^  [a-z][a-z-]*:\n", workflow[start + 1 :], re.M)
    end = start + 1 + end_match.start() if end_match else len(workflow)
    return workflow[start:end]


class DocsOrchestration(unittest.TestCase):
    def test_opt_in_and_wrapper_inputs_preserve_existing_default(self):
        for workflow in (APP, PACKAGE, CONTAINER):
            with self.subTest(workflow=workflow[:32]):
                self.assertRegex(workflow, r"enable-docs:\n\s+description:.*\n\s+required: false\n\s+type: boolean\n\s+default: false")
                for input_name in ("docs-mode", "docs-source-dir", "docs-path", "docs-base-path",
                                   "docs-mdd-version", "docs-site-build-command", "docs-site-output-dir"):
                    self.assertIn(f"{input_name}:", workflow)
        self.assertIn("uses: ./.github/workflows/docs.yml", APP)
        self.assertIn("uses: ./.github/workflows/docs.yml", PACKAGE)
        self.assertIn("enable-docs: ${{ inputs.enable-docs }}", CONTAINER)

    def test_merge_mode_builds_and_uploads_landing_site_before_docs(self):
        section = job_section(DOCS, "build")
        self.assertLess(section.index("Build existing Pages site"), section.index("Upload existing Pages site"))
        self.assertLess(section.index("Upload existing Pages site"), section.index("Build MDD docs"))
        self.assertIn("docs-mode=merge requires docs-site-build-command", section)
        self.assertIn("did not create docs-site-output-dir", section)
        self.assertIn("wgtechlabs/docs-build-flow-action@6fbd33d0579a08ddedfddfed2da2843c75d659e2 # v0.2.1", section)
        self.assertIn("Expected exactly one final github-pages artifact", section)
        self.assertIn("cmp \"$file\"", section)

    def test_merge_artifact_preserves_landing_content_and_contains_docs_outputs(self):
        landing = {
            "index.html": b"<html>landing unchanged</html>\n",
            "assets/app.css": b"body { color: teal; }\n",
            "assets/logo.svg": b"<svg>logo</svg>\n",
        }
        docs = {
            "docs/index.html": b"<h1>Docs</h1>\n",
            "docs/_mdd/search-index.json": b'{"pages":[]}\n',
            "docs/llms.txt": b"# Docs\n",
            "docs/assets/site.css": b".docs {}\n",
        }
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            site = root / "site"
            for relative, data in {**landing, **docs}.items():
                target = site / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
            archive_path = root / "github-pages.tar"
            with tarfile.open(archive_path, "w") as archive:
                for path in sorted(site.rglob("*")):
                    if path.is_file():
                        archive.add(path, arcname=path.relative_to(site))
            extracted = root / "extracted"
            extracted.mkdir()
            with tarfile.open(archive_path) as archive:
                archive.extractall(extracted, filter="data")
            for relative, data in landing.items():
                self.assertEqual((extracted / relative).read_bytes(), data)
            for relative, data in docs.items():
                self.assertEqual((extracted / relative).read_bytes(), data)

    def test_deployment_and_release_gates_are_closed_by_default(self):
        build = job_section(DOCS, "build")
        self.assertIn("github.event_name == 'workflow_dispatch' && (github.ref == format('refs/heads/{0}', inputs.main-branch) || github.ref == format('refs/heads/{0}', inputs.dev-branch))", build)
        deploy = job_section(DOCS, "deploy")
        self.assertIn("inputs.main-branch", deploy)
        self.assertIn("github.event_name == 'push'", deploy)
        self.assertIn("github.event_name == 'workflow_dispatch'", deploy)
        self.assertIn("inputs.main-branch", deploy)
        self.assertIn("github.event_name != 'pull_request'", job_section(DOCS, "not-applicable"))
        self.assertNotIn("github.event_name == 'release'", job_section(DOCS, "build"))
        self.assertNotIn("permissions:", deploy)
        self.assertNotIn("permissions:", build)
        for workflow, names in ((APP, ("package", "container", "source-finalize", "release")),
                                (PACKAGE, ("package", "source-finalize", "release"))):
            for name in names:
                with self.subTest(workflow="app" if workflow == APP else "package", job=name):
                    section = job_section(workflow, name)
                    self.assertIn("(!inputs.enable-docs || needs.docs.result == 'success')", section)
        self.assertIn("(inputs.enable-package || inputs.enable-container)", job_section(APP, "release"))
        self.assertIn("needs.package.outputs.all-selected-registries-published == 'true'", job_section(PACKAGE, "release"))

    def test_actions_fixture_calls_the_orchestration_entrypoint_in_both_modes(self):
        for file_name, workflow_name, mode in (
            ("test-docs-standalone.yml", "Docs standalone integration", "standalone"),
            ("test-docs-merge.yml", "Docs merge integration", "merge"),
        ):
            with self.subTest(job=file_name):
                fixture = (ROOT / ".github/workflows" / file_name).read_text()
                section = job_section(fixture, "docs")
                self.assertIn(f"name: {workflow_name}", fixture)
                self.assertIn("uses: ./.github/workflows/app.yml", section)
                self.assertIn("enable-docs: true", section)
                self.assertIn(f"docs-mode: {mode}", section)
                self.assertIn("tests/fixtures/mdd", section)
                if mode == "merge":
                    self.assertIn("dev-branch: feature/docs-orchestration", section)
                for scope in ("contents: write", "packages: write", "pull-requests: write",
                              "security-events: write", "actions: write", "pages: write", "id-token: write"):
                    self.assertIn(scope, section)
        disabled_workflow = (ROOT / ".github/workflows/test-docs-disabled.yml").read_text()
        disabled = job_section(disabled_workflow, "docs-disabled")
        self.assertIn("enable-docs: false", disabled)
        for baseline in ("contents: write", "packages: write", "pull-requests: write",
                         "security-events: write", "actions: read"):
            self.assertIn(baseline, disabled)
        self.assertNotIn("pages: write", disabled)
        self.assertNotIn("id-token: write", disabled)
        self.assertNotIn("actions: write", disabled)

    def test_fork_validation_has_read_only_permission_and_no_deploy_path(self):
        fork = job_section(DOCS, "fork-validation")
        self.assertIn("contents: read", fork)
        self.assertNotIn("actions: write", fork)
        self.assertNotIn("pages: write", fork)
        self.assertIn("head.repo.full_name != github.repository", fork)
        self.assertIn("docs-build-flow-action", fork)
        self.assertIn("wgtechlabs/mdd:$MDD_VERSION", fork)


if __name__ == "__main__":
    unittest.main(verbosity=2)
