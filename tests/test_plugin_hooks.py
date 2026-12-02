"""Plugin hooks protect generated requests but leave sibling responses editable."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

HOOK = (
    Path(__file__).resolve().parents[1]
    / "plugins"
    / "prodeng"
    / "hooks"
    / "scripts"
    / "protect_generated.py"
)
REVIEW_AGENT = (
    Path(__file__).resolve().parents[1] / "plugins" / "prodeng" / "agents" / "prodeng-review.md"
)


def _attempt_write(
    path: str, *, action: str = "write", root: Path | None = None
) -> subprocess.CompletedProcess[str]:
    payload = {
        "working_dir": str(root) if root is not None else None,
        "tool_name": "file_editor",
        "tool_input": {"command": action, "path": path, "content": "generated"},
    }
    return subprocess.run(
        [sys.executable, str(HOOK)],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        check=False,
    )


def test_generated_outputs_and_owned_liaison_response_are_protected(tmp_path: Path) -> None:
    liaison = tmp_path / "liaison"
    liaison.mkdir()
    for identifier, owner in (("request", "prodeng"), ("sister", "sim")):
        (liaison / f"{identifier}.ux-request.json").write_text(
            json.dumps({"target_agent": owner}), encoding="utf-8"
        )
    for action in ("view", "write"):
        assert (
            _attempt_write(
                "liaison/sister.ux-response.json", action=action, root=tmp_path
            ).returncode
            == 0
        )
    assert (
        _attempt_write("liaison/request.ux-response.json", action="view", root=tmp_path).returncode
        == 0
    )
    assert _attempt_write("out/product/control-plan.csv").returncode == 2
    for path in (
        "out/product/inspection-plan.json",
        "out/product/factory-test-spec.json",
        "out/product/renders/work-instruction-OP01-p2.png",
    ):
        assert _attempt_write(path, root=tmp_path).returncode == 2
        assert _attempt_write(path, action="view", root=tmp_path).returncode == 0
    assert _attempt_write("kettle.prodeng-request.json").returncode == 2
    assert _attempt_write("liaison/request.ux-response.json", root=tmp_path).returncode == 2
    assert _attempt_write("observations/prodeng/decisions.jsonl").returncode == 2
    assert _attempt_write("observations/prodeng/impressions.jsonl").returncode == 2
    assert _attempt_write("observations/prodeng/vision-reviews.jsonl").returncode == 2
    assert _attempt_write("observations/prodeng/records-status.json").returncode == 2
    assert _attempt_write("kettle.prodeng-response.json").returncode == 0
    assert _attempt_write("observations/ux/decisions.jsonl").returncode == 0
    assert _attempt_write("out/beacon/ux-report.json").returncode == 0
    assert _attempt_write("out/circuit/board.kicad_sch").returncode == 0
    assert _attempt_write("wire/out/design-report.json").returncode == 0
    assert _attempt_write("wire/out/manifest.json").returncode == 0
    assert _attempt_write("out/firmware/control-plan.csv").returncode == 2
    assert _attempt_write("build/manifest.json").returncode == 0

    mkdir_res = subprocess.run(
        [sys.executable, str(HOOK)],
        input=json.dumps(
            {"tool_name": "terminal", "tool_input": {"command": "mkdir -p out/beacon"}}
        ),
        capture_output=True,
        text=True,
        check=False,
    )
    assert mkdir_res.returncode == 0


def test_doctor_accepts_warn_flag() -> None:
    from prodeng.cli import main

    assert main(["doctor", "--warn"]) == 0


def test_review_agent_has_view_only_visual_hooks() -> None:
    source = REVIEW_AGENT.read_text(encoding="utf-8")
    frontmatter = source.split("---", 2)[1]

    assert "  - file_editor" in frontmatter
    assert "  - VisionInspectTool" in frontmatter
    assert "  - ThinkTool" in frontmatter
    assert "mcp_config:" in frontmatter
    assert "  prodeng:" in frontmatter
    assert "matcher: file_editor|apply_patch|terminal" in frontmatter
    assert "name: protect-generated" in frontmatter
    assert "matcher: inspect_image_with_vision" in frontmatter
    assert "name: record-vision-tool-event" in frontmatter
    assert "matcher: file_editor|terminal|prodeng_render|prodeng_author" in frontmatter
    assert "name: record-image-observation" in frontmatter
    assert "`file_editor view`" in source
    assert "use `view` only" in source
    assert "The only writes you may make are VRP records" in " ".join(source.split())
