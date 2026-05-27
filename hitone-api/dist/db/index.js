import { drizzle } from "drizzle-orm/postgres-js";
import postgres from "postgres";
import { loadEnv } from "../config/env.js";
import * as schema from "./schema.js";
let client = null;
let db = null;
export function getDb() {
    if (db)
        return db;
    const env = loadEnv();
    if (!env.DATABASE_URL) {
        throw new Error("DATABASE_URL is required");
    }
    client = postgres(env.DATABASE_URL, { max: 10 });
    db = drizzle(client, { schema });
    return db;
}
export async function closeDb() {
    if (client) {
        await client.end();
        client = null;
        db = null;
    }
}
export { schema };
//# sourceMappingURL=index.js.map