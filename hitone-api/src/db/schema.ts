import {
  customType,
  pgTable,
  text,
  timestamp,
  uuid,
} from "drizzle-orm/pg-core";

const bytea = customType<{ data: Buffer; driverData: Buffer }>({
  dataType() {
    return "bytea";
  },
});

export const users = pgTable("users", {
  id: uuid("id").primaryKey().defaultRandom(),
  privyUserId: text("privy_user_id").notNull().unique(),
  walletAddress: text("wallet_address").notNull(),
  username: text("username").unique(),
  profileImage: bytea("profile_image"),
  profileImageMime: text("profile_image_mime"),
  refCode: text("ref_code").notNull().unique(),
  referredById: uuid("referred_by_id"),
  status: text("status").notNull().default("active"),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
});

export type UserRow = typeof users.$inferSelect;
export type NewUserRow = typeof users.$inferInsert;
