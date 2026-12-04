import { mkdir, rename, writeFile } from "node:fs/promises";
import { randomUUID } from "node:crypto";
import { join } from "node:path";

export default {
  id: "anime-mascot",
  setup(ctx) {
    const controller = new AbortController();
    const folder = process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "AnimeMascot");

    if (process.platform !== "win32" || !folder) {
      return () => controller.abort();
    }

    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({
          types: ["session.execution.succeeded"],
          signal: controller.signal,
        })) {
          if (event.type !== "session.execution.succeeded") continue;
          try {
            await mkdir(folder, { recursive: true });
            const name = `event-${randomUUID()}.json`;
            const temporary = join(folder, `.${name}.tmp`);
            await writeFile(temporary, JSON.stringify({ state: "celebrate", time: new Date().toISOString() }));
            await rename(temporary, join(folder, name));
          } catch {
            // The companion must never interrupt an OpenCode session.
          }
        }
      } catch (error) {
        if (!controller.signal.aborted) console.error("Anime Mascot event listener stopped:", error);
      }
    })();
    return () => controller.abort();
  },
};
