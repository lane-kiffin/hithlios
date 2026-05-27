import postgres from "postgres";
import * as schema from "./schema.js";
export declare function getDb(): import("drizzle-orm/postgres-js").PostgresJsDatabase<typeof schema> & {
    $client: postgres.Sql<{}>;
};
export declare function closeDb(): Promise<void>;
export { schema };
