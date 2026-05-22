#!/usr/bin/env python3
"""将 管理后台.html 拆分为 Axure 内联框架可用的独立页面 HTML。"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "管理后台.html"
OUT = ROOT / "管理后台_axure" / "pages"

# (page_id, title, start_line, end_line) 1-based, end inclusive inner content only
PAGE_RANGES = [
    ("dashboard", "工作台", 155, 189),
    ("capability", "能力中心", 194, 315),
    ("finance", "财务中心", 320, 529),
    ("support", "服务支持", 534, 537),
    ("api-docs", "API 文档", 542, 545),
    ("pricing", "产品定价", 550, 553),
    ("user", "用户中心", 558, 601),
]

NAV_ITEMS = [
    ("dashboard", "工作台"),
    ("capability", "能力中心"),
    ("finance", "财务中心"),
    ("support", "服务支持"),
    ("api-docs", "API 文档"),
    ("pricing", "产品定价"),
    ("user", "用户中心"),
]


def build_nav(active: str) -> str:
    lines = ['<nav class="space-y-1">']
    for page_id, label in NAV_ITEMS:
        cls = "flex items-center px-6 py-3 bg-primary/10 text-primary font-medium"
        if page_id != active:
            cls = "flex items-center px-6 py-3 text-dark-text hover:bg-gray-bg"
        lines.append(
            f'<a href="{page_id}.html" class="{cls}">'
            f'<svg class="w-5 h-5 mr-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">'
            f'<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 12h16M4 18h16"></path>'
            f"</svg>{label}</a>"
        )
    lines.append("</nav>")
    return "\n".join(lines)


def page_shell(head: str, active: str, title: str, main_content: str, footer_script: str = "") -> str:
    nav = build_nav(active)
    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>宠拍档开放平台 - {title}</title>
{head}
</head>
<body class="bg-white font-sans text-dark-text">
    <div class="border-2 border-blue-500 mx-auto" style="max-width: 1200px;">
        <header class="border-b border-gray-border px-6 py-4 flex justify-between items-center">
            <h1 class="text-xl font-bold">宠拍档开放平台</h1>
            <div class="flex items-center gap-4">
                <span class="text-dark-text">Frankyy</span>
                <svg class="w-8 h-8" fill="currentColor" viewBox="0 0 24 24">
                    <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm0 3c1.66 0 3 1.34 3 3s-1.34 3-3 3-3-1.34-3-3 1.34-3 3-3zm0 14.2c-2.5 0-4.71-1.28-6-3.22.03-1.99 4-3.08 6-3.08 1.99 0 5.97 1.09 6 3.08-1.29 1.94-3.5 3.22-6 3.22z"></path>
                </svg>
            </div>
        </header>
        <div class="flex">
            <aside class="w-48 border-r border-gray-border min-h-[800px] py-4">
                {nav}
            </aside>
            <main class="flex-1 p-6">
{main_content}
            </main>
        </div>
    </div>
{footer_script}
</body>
</html>
"""


def main():
    lines = SRC.read_text(encoding="utf-8").splitlines()
    html = "\n".join(lines)

    head_match = re.search(
        r'(<script src="https://cdn\.tailwindcss\.com">.*?</style>)',
        html,
        re.S,
    )
    if not head_match:
        raise SystemExit("head block not found")
    head = head_match.group(1)

    dashboard_script = ""
    if True:
        script_match = re.search(
            r"(// ==================== 工作台 - ECharts 图表 ====================.*?)(?=// ==================== 能力中心|// ==================== 财务中心|</script>)",
            html,
            re.S,
        )
        init_match = re.search(
            r"(function initCharts\(\) \{.*?\n        \})\n",
            html,
            re.S,
        )
        tail_match = re.search(
            r"showPage\('dashboard'\);",
            html,
        )
        if init_match:
            dashboard_script = f"""<script>
        let tokenChart = null;
        let costChart = null;
{init_match.group(1)}
        document.addEventListener('DOMContentLoaded', function() {{
            initCharts();
            setTimeout(function() {{
                if (tokenChart) tokenChart.resize();
                if (costChart) costChart.resize();
            }}, 200);
        }});
    </script>"""

    OUT.mkdir(parents=True, exist_ok=True)

    for page_id, title, start, end in PAGE_RANGES:
        content_lines = lines[start - 1 : end]
        content = "\n".join(content_lines)
        footer = dashboard_script if page_id == "dashboard" else ""
        doc = page_shell(head, page_id, title, content, footer)
        out_path = OUT / f"{page_id}.html"
        out_path.write_text(doc, encoding="utf-8")
        print("wrote", out_path.name)

    index = """<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="UTF-8">
<meta http-equiv="refresh" content="0;url=dashboard.html"></head>
<body><p><a href="dashboard.html">宠拍档开放平台 - 工作台</a></p></body></html>"""
    (OUT / "index.html").write_text(index, encoding="utf-8")

    # copy full html for reference
    ref = ROOT / "管理后台_axure" / "管理后台_完整版.html"
    ref.write_text(html, encoding="utf-8")
    print("wrote reference", ref.name)
    print("done:", OUT)


if __name__ == "__main__":
    main()
