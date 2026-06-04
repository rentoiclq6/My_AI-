#!/usr/bin/env python3
"""
论文检索脚本 — Paper Retrieval Script

独立运行的 arXiv 论文搜索工具，内建 fail-fast 错误处理：
- 任何 API 错误立即退出（不重试、不降级、不猜测）
- 退出码语义：0=成功有结果, 1=成功无结果, 2=致命错误

Usage:
    python search_papers.py --query "test-time adaptation" --max-results 10
    python search_papers.py --query "multimodal learning" --categories cs.CV cs.LG --months 6
"""

from __future__ import annotations

import argparse
import json
import os
import re
import ssl
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional

# Windows GBK 终端兼容：强制使用 UTF-8 输出
if sys.platform == "win32":
    sys.stdout.reconfigure(encoding="utf-8")  # type: ignore[attr-defined]
    os.environ["PYTHONIOENCODING"] = "utf-8"

# ============================================================
# Fail-fast 包装器
# ============================================================


class FatalError(Exception):
    """致命错误 — 终止所有处理，不重试。"""
    pass


def die(message: str, exit_code: int = 2) -> None:
    """打印错误并退出。永远不会成功返回。"""
    print(f"\n❌ 致命错误: {message}", file=sys.stderr)
    sys.exit(exit_code)


def safe_http_get(url: str, timeout: int = 30) -> str:
    """带错误检测的 HTTP GET。任何异常直接致命退出。"""
    try:
        ctx = ssl.create_default_context()
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
        with urllib.request.urlopen(url, timeout=timeout, context=ctx) as resp:
            status = resp.status
            if status >= 400:
                die(f"HTTP {status} — {url}")
            return resp.read().decode("utf-8")
    except urllib.error.HTTPError as e:
        msg = f"HTTP {e.code}"
        if e.code == 429:
            msg += " — API 限流（请求过于频繁），请等待后重试"
        elif e.code == 403:
            msg += " — 访问被拒绝"
        elif e.code == 503:
            msg += " — 服务暂时不可用"
        else:
            msg += f" — {e.reason}"
        die(f"{msg}（{url}）")
    except urllib.error.URLError as e:
        die(f"网络连接失败 — {url} （{e.reason}）")
    except TimeoutError:
        die(f"请求超时（{timeout}s）— {url}")
    except Exception as e:
        die(f"未知网络错误 — {url} （{e}）")


# ============================================================
# arXiv 搜索（核心功能）
# ============================================================


def search_arxiv(
    query: str,
    max_results: int = 20,
    categories: Optional[List[str]] = None,
    months: int = 3,
) -> List[Dict[str, Any]]:
    """搜索 arXiv，失败立即退出。"""
    import feedparser  # 延迟导入，让缺失依赖尽早暴露

    base_url = "https://export.arxiv.org/api/query?"

    # 构建查询
    if categories:
        cat_query = urllib.parse.quote_plus(" OR ".join([f"cat:{cat}" for cat in categories]))
        search_query = f"search_query=({cat_query})+AND+all:{urllib.parse.quote_plus(query)}"
    else:
        search_query = f"search_query=all:{urllib.parse.quote_plus(query)}"

    params = f"&start=0&max_results={max_results}&sortBy=submittedDate&sortOrder=descending"
    url = base_url + search_query + params

    print(f"🔍 [arXiv] 搜索中: {query}", flush=True)
    print(f"    API: {url[:120]}...", flush=True)

    # 获取并解析
    raw_xml = safe_http_get(url)

    try:
        feed = feedparser.parse(raw_xml)
    except Exception as e:
        die(f"arXiv 响应 XML 解析失败: {e}")

    # 检测 API 错误（feedparser 不抛出异常，需手动检查）
    if not feed.entries:
        # 检查是否有错误信息
        if hasattr(feed, "bozo") and feed.bozo and hasattr(feed, "bozo_exception"):
            die(f"arXiv API 返回异常响应: {feed.bozo_exception}")
        # 空结果不是错误
        print("📭 [arXiv] 未找到匹配论文")
        return []

    # 解析论文条目
    papers: List[Dict[str, Any]] = []
    cutoff = datetime.now() - timedelta(days=months * 30)

    for entry in feed.entries:
        try:
            published = datetime(*entry.published_parsed[:6])
        except (AttributeError, TypeError, ValueError) as e:
            print(f"⚠️  跳过无效日期的条目: {e}", file=sys.stderr)
            continue

        if published < cutoff:
            continue

        authors = [a.name for a in entry.authors] if hasattr(entry, "authors") and entry.authors else []
        first_author = authors[0] if authors else "Unknown"
        arxiv_id = entry.id.split("/abs/")[-1]
        summary = re.sub(r"\s+", " ", entry.summary).strip()
        categories_list = [tag.term for tag in getattr(entry, "tags", [])]

        papers.append({
            "source": "arxiv",
            "title": entry.title.strip().replace("\n", " "),
            "authors": authors,
            "first_author": first_author,
            "summary": summary,
            "published": published.strftime("%Y-%m-%d"),
            "id": arxiv_id,
            "arxiv_id": arxiv_id,
            "link": f"https://arxiv.org/abs/{arxiv_id}",
            "pdf_link": f"https://arxiv.org/pdf/{arxiv_id}.pdf",
            "categories": categories_list,
        })

    print(f"✅ [arXiv] 找到 {len(papers)} 篇论文（{months}个月内）")
    return papers


# ============================================================
# 输出
# ============================================================


def print_papers(papers: List[Dict], limit: int = 5) -> None:
    """结构化输出论文列表。"""
    if not papers:
        print("\n📭 没有找到匹配的论文。")
        return

    count = min(limit, len(papers))
    print(f"\n{'='*60}")
    print(f"📄 Top {count} 篇论文")
    print(f"{'='*60}\n")

    for i, paper in enumerate(papers[:count], 1):
        print(f"## [{i}] {paper['title']}")
        print()
        print(f"- 📅 时间: {paper['published']}")
        print(f"- 👤 作者: {', '.join(paper['authors'][:5])}{' et al.' if len(paper['authors']) > 5 else ''}")
        print(f"- 🔗 链接: [arXiv]({paper['link']}) | [PDF]({paper['pdf_link']})")
        if paper.get("categories"):
            print(f"- 🏷️  分类: {', '.join(paper['categories'][:8])}")
        print()
        # 摘要截断 250 字
        summary = paper["summary"]
        if len(summary) > 250:
            summary = summary[:250] + "..."
        print(f"   {summary}")
        print()


# ============================================================
# 主入口（fail-fast）
# ============================================================


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="论文检索工具 — Paper Retrieval Tool",
        epilog="错误处理：任何 API 错误立即退出，不重试。退出码 0=有结果, 1=无结果, 2=错误",
    )
    parser.add_argument("--query", "-q", type=str, required=True, help="搜索关键词")
    parser.add_argument("--max-results", "-n", type=int, default=20, help="最大结果数（默认 20）")
    parser.add_argument("--categories", "-c", nargs="+",
                        default=["cs.AI", "cs.LG", "cs.CV", "cs.CL", "stat.ML"],
                        help="arXiv 分类过滤")
    parser.add_argument("--months", "-m", type=int, default=3, help="时间范围（月，默认 3）")
    parser.add_argument("--output", "-o", type=str, help="输出 JSON 文件路径")
    parser.add_argument("--limit", "-l", type=int, default=5, help="显示条数（默认 5）")
    return parser.parse_args()


def main() -> None:
    # 预检依赖
    try:
        import feedparser  # noqa: F401 — 用于解析 arXiv XML
    except ImportError:
        die("缺少依赖: feedparser。请运行: pip install feedparser")

    args = parse_args()

    if not args.query.strip():
        die("查询关键词不能为空。请使用 --query 指定搜索内容。")

    print(f"\n📚 论文检索启动")
    print(f"{'='*60}")
    print(f"   查询:     {args.query}")
    print(f"   分类:     {', '.join(args.categories)}")
    print(f"   时间窗口: {args.months} 个月")
    print(f"   最大结果: {args.max_results}")
    print(f"{'='*60}\n")

    # 执行搜索（任何错误会在 search_arxiv 内部 die()）
    papers = search_arxiv(
        query=args.query,
        max_results=args.max_results,
        categories=args.categories,
        months=args.months,
    )

    # 输出
    if args.output:
        try:
            with open(args.output, "w", encoding="utf-8") as f:
                json.dump(papers, f, ensure_ascii=False, indent=2)
            print(f"💾 结果已保存到: {args.output}")
        except OSError as e:
            die(f"无法写入输出文件 {args.output}: {e}")

    print_papers(papers, limit=args.limit)

    if not papers:
        print("\n💡 提示: 尝试更宽的关键词、增加 --months 或添加更多 --categories")
        sys.exit(1)

    sys.exit(0)


if __name__ == "__main__":
    main()
