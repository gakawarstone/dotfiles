// Reads web pages with fcb, the Blood port of Firecrawl Local. fcb cannot search,
// so web_search from pi-web-access stays the way to find pages.
import { mkdtemp, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  DEFAULT_MAX_BYTES,
  DEFAULT_MAX_LINES,
  type ExtensionAPI,
  formatSize,
  truncateHead,
} from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

// Nix replaces this with the store path, because Pi may start without the profile in PATH.
const FCB = "@fcb@";

const limits = `Output is cut at ${DEFAULT_MAX_LINES} lines or ${formatSize(DEFAULT_MAX_BYTES)}, and the full text is saved to a file.`;

// Returns a normalized URL, which also keeps a value such as "--out" from becoming a flag.
function webUrl(value: string): string {
  const url = URL.canParse(value) ? new URL(value) : undefined;
  if (url?.protocol !== "https:" && url?.protocol !== "http:") {
    throw new Error(`Expected an http or https URL: ${value}`);
  }
  return url.href;
}

async function textResult(text: string) {
  const cut = truncateHead(text, { maxLines: DEFAULT_MAX_LINES, maxBytes: DEFAULT_MAX_BYTES });
  let output = cut.content;
  if (cut.truncated) {
    const file = join(await mkdtemp(join(tmpdir(), "pi-firecrawl-")), "output.md");
    await writeFile(file, text);
    output += `\n\n[Showing ${cut.outputLines} of ${cut.totalLines} lines. Full output: ${file}]`;
  }
  return { content: [{ type: "text" as const, text: output }], details: undefined };
}

export default function (pi: ExtensionAPI) {
  // --public-only keeps a page from sending the agent to the local network.
  async function fcb(args: string[], timeout: number, signal?: AbortSignal) {
    const result = await pi.exec(FCB, [...args, "--public-only"], { signal, timeout });
    if (signal?.aborted) throw new Error("Cancelled");
    if (result.killed) throw new Error(`fcb did not finish within ${timeout / 1000} seconds`);
    if (result.code !== 0) {
      throw new Error(result.stderr.trim() || `fcb exited with code ${result.code}`);
    }
    return result;
  }

  pi.registerTool({
    name: "firecrawl_scrape",
    label: "Firecrawl Scrape",
    description: `Read one public web page as Markdown. It does not run JavaScript. ${limits}`,
    promptSnippet: "Read a web page as Markdown",
    promptGuidelines: [
      "Use firecrawl_scrape instead of fetch_content to read web pages, including pages found with web_search.",
      "Use fetch_content for GitHub repositories, YouTube videos and PDFs, and when firecrawl_scrape fails or returns an incomplete page.",
    ],
    parameters: Type.Object({
      url: Type.String({ description: "Page URL" }),
      fullPage: Type.Optional(
        Type.Boolean({ description: "Keep navigation, header and footer (default: false)" }),
      ),
    }),
    async execute(_id, params, signal) {
      const args = ["scrape", webUrl(params.url), "--markdown"];
      if (params.fullPage) args.push("--full-page");
      const { stdout, stderr } = await fcb(args, 60_000, signal);
      if (!stdout.trim()) throw new Error("The page has no readable text");
      // fcb exits with 0 for a bot check and reports it as a warning.
      return textResult([stderr.trim(), stdout.trim()].filter(Boolean).join("\n\n"));
    },
  });

  pi.registerTool({
    name: "firecrawl_map",
    label: "Firecrawl Map",
    description: `List the URLs of a public website. ${limits}`,
    promptSnippet: "List the URLs of a website",
    parameters: Type.Object({
      url: Type.String({ description: "Website URL" }),
      search: Type.Optional(Type.String({ description: "Return only URLs that match this text" })),
      limit: Type.Optional(
        Type.Integer({ minimum: 1, maximum: 5000, description: "Maximum URLs (default: 100)" }),
      ),
    }),
    async execute(_id, params, signal) {
      const args = ["map", webUrl(params.url), "--limit", String(params.limit ?? 100)];
      if (params.search) args.push("--search", params.search);
      const { stdout } = await fcb(args, 120_000, signal);
      const { links } = JSON.parse(stdout) as { links: string[] };
      return textResult(links.join("\n") || "No URLs found");
    },
  });

  pi.registerTool({
    name: "firecrawl_crawl",
    label: "Firecrawl Crawl",
    description:
      "Save several pages of a public website as Markdown files. Returns the directory and a list of file names, URLs and titles.",
    promptSnippet: "Save several pages of a website as Markdown files",
    parameters: Type.Object({
      url: Type.String({ description: "URL to start from" }),
      limit: Type.Optional(
        Type.Integer({ minimum: 1, maximum: 500, description: "Maximum pages (default: 20)" }),
      ),
    }),
    async execute(_id, params, signal) {
      const url = webUrl(params.url);
      const directory = await mkdtemp(join(tmpdir(), "pi-firecrawl-"));
      const args = ["crawl", url, "--limit", String(params.limit ?? 20), "--out", directory];
      const { stdout, stderr } = await fcb(args, 300_000, signal);
      return textResult(`Directory: ${directory}\n${stderr.trim()}\n\n${stdout.trim()}`);
    },
  });
}
