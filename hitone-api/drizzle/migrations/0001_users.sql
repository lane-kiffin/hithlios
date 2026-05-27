CREATE TABLE IF NOT EXISTS "users" (
  "id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
  "privy_user_id" text NOT NULL,
  "wallet_address" text NOT NULL,
  "username" text,
  "profile_image" bytea,
  "profile_image_mime" text,
  "ref_code" text NOT NULL,
  "referred_by_id" uuid,
  "status" text DEFAULT 'active' NOT NULL,
  "created_at" timestamptz DEFAULT now() NOT NULL,
  "updated_at" timestamptz DEFAULT now() NOT NULL,
  CONSTRAINT "users_privy_user_id_unique" UNIQUE("privy_user_id"),
  CONSTRAINT "users_username_unique" UNIQUE("username"),
  CONSTRAINT "users_ref_code_unique" UNIQUE("ref_code")
);

CREATE INDEX IF NOT EXISTS "users_wallet_address_idx" ON "users" ("wallet_address");
CREATE INDEX IF NOT EXISTS "users_referred_by_id_idx" ON "users" ("referred_by_id");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'users_referred_by_id_users_id_fk'
  ) THEN
    ALTER TABLE "users"
      ADD CONSTRAINT "users_referred_by_id_users_id_fk"
      FOREIGN KEY ("referred_by_id") REFERENCES "users"("id")
      ON DELETE SET NULL;
  END IF;
END $$;
