import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import postgres from "postgres";
import { loadEnv } from "../config/env.js";
const __dirname = dirname(fileURLToPath(import.meta.url));
async function migrate() {
    const env = loadEnv();
    if (!env.DATABASE_URL) {
        throw new Error("DATABASE_URL is required to run migrations");
    }
    const sql = postgres(env.DATABASE_URL, { max: 1 });
    const migrationPath = join(__dirname, "../../drizzle/migrations/0001_users.sql");
    const migrationSql = readFileSync(migrationPath, "utf8");
    console.log("Running database migrations...");
    await sql.unsafe(migrationSql);
    await sql.end();
    console.log("Migrations complete.");
}
migrate().catch((error) => {
    console.error("Migration failed:", error);
    process.exit(1);
});
//# sourceMappingURL=migrate.js.map