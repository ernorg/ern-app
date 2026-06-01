import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    -- Fail fast if old block-level tables contain data (avoid silent data loss)
    DO $$
    BEGIN
      IF to_regclass('pages_blocks_team_rels') IS NOT NULL
         AND EXISTS (SELECT 1 FROM "pages_blocks_team_rels" LIMIT 1) THEN
        RAISE EXCEPTION 'pages_blocks_team_rels has data; migrate rows before dropping';
      END IF;
      IF to_regclass('_pages_v_blocks_team_rels') IS NOT NULL
         AND EXISTS (SELECT 1 FROM "_pages_v_blocks_team_rels" LIMIT 1) THEN
        RAISE EXCEPTION '_pages_v_blocks_team_rels has data; migrate rows before dropping';
      END IF;
    END $$;

    -- Drop the incorrectly created block-level rels tables
    DROP TABLE IF EXISTS "_pages_v_blocks_team_rels" CASCADE;
    DROP TABLE IF EXISTS "pages_blocks_team_rels" CASCADE;

    -- Create collection-level pages_rels table (what Payload actually expects)
    CREATE TABLE "pages_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" integer NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    -- Create versioned collection-level _pages_v_rels table
    CREATE TABLE "_pages_v_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" integer NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    -- Foreign keys for pages_rels
    ALTER TABLE "pages_rels" ADD CONSTRAINT "pages_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "pages"("id") ON DELETE CASCADE;
    ALTER TABLE "pages_rels" ADD CONSTRAINT "pages_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Foreign keys for _pages_v_rels
    ALTER TABLE "_pages_v_rels" ADD CONSTRAINT "_pages_v_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "_pages_v"("id") ON DELETE CASCADE;
    ALTER TABLE "_pages_v_rels" ADD CONSTRAINT "_pages_v_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Indexes for pages_rels
    CREATE INDEX "pages_rels_order_idx" ON "pages_rels" USING btree ("order");
    CREATE INDEX "pages_rels_parent_idx" ON "pages_rels" USING btree ("parent_id");
    CREATE INDEX "pages_rels_path_idx" ON "pages_rels" USING btree ("path");
    CREATE INDEX "pages_rels_team_members_id_idx" ON "pages_rels" USING btree ("team_members_id");

    -- Indexes for _pages_v_rels
    CREATE INDEX "_pages_v_rels_order_idx" ON "_pages_v_rels" USING btree ("order");
    CREATE INDEX "_pages_v_rels_parent_idx" ON "_pages_v_rels" USING btree ("parent_id");
    CREATE INDEX "_pages_v_rels_path_idx" ON "_pages_v_rels" USING btree ("path");
    CREATE INDEX "_pages_v_rels_team_members_id_idx" ON "_pages_v_rels" USING btree ("team_members_id");

    -- Add team_members_id column to payload_locked_documents_rels
    ALTER TABLE "payload_locked_documents_rels"
      ADD COLUMN IF NOT EXISTS "team_members_id" integer;
    DO $$ BEGIN
      ALTER TABLE "payload_locked_documents_rels" ADD CONSTRAINT "payload_locked_documents_rels_team_members_fk"
        FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END $$;
    CREATE INDEX IF NOT EXISTS "payload_locked_documents_rels_team_members_id_idx"
      ON "payload_locked_documents_rels" USING btree ("team_members_id");
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	await db.execute(sql`
    -- Remove team_members from payload_locked_documents_rels
    ALTER TABLE "payload_locked_documents_rels" DROP CONSTRAINT IF EXISTS "payload_locked_documents_rels_team_members_fk";
    ALTER TABLE "payload_locked_documents_rels" DROP COLUMN IF EXISTS "team_members_id";

    -- Drop collection-level rels tables
    DROP TABLE IF EXISTS "_pages_v_rels" CASCADE;
    DROP TABLE IF EXISTS "pages_rels" CASCADE;

    -- Recreate the block-level rels tables (original state)
    CREATE TABLE "pages_blocks_team_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" varchar NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    CREATE TABLE "_pages_v_blocks_team_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" integer NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    ALTER TABLE "pages_blocks_team_rels" ADD CONSTRAINT "pages_blocks_team_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "pages_blocks_team"("id") ON DELETE CASCADE;
    ALTER TABLE "pages_blocks_team_rels" ADD CONSTRAINT "pages_blocks_team_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;
    ALTER TABLE "_pages_v_blocks_team_rels" ADD CONSTRAINT "_pages_v_blocks_team_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "_pages_v_blocks_team"("id") ON DELETE CASCADE;
    ALTER TABLE "_pages_v_blocks_team_rels" ADD CONSTRAINT "_pages_v_blocks_team_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Restore original indexes for block-level rels tables
    CREATE INDEX "pages_blocks_team_rels_order_idx" ON "pages_blocks_team_rels" USING btree ("order");
    CREATE INDEX "pages_blocks_team_rels_parent_idx" ON "pages_blocks_team_rels" USING btree ("parent_id");
    CREATE INDEX "pages_blocks_team_rels_path_idx" ON "pages_blocks_team_rels" USING btree ("path");
    CREATE INDEX "pages_blocks_team_rels_team_members_idx" ON "pages_blocks_team_rels" USING btree ("team_members_id");

    CREATE INDEX "_pages_v_blocks_team_rels_order_idx" ON "_pages_v_blocks_team_rels" USING btree ("order");
    CREATE INDEX "_pages_v_blocks_team_rels_parent_idx" ON "_pages_v_blocks_team_rels" USING btree ("parent_id");
    CREATE INDEX "_pages_v_blocks_team_rels_path_idx" ON "_pages_v_blocks_team_rels" USING btree ("path");
    CREATE INDEX "_pages_v_blocks_team_rels_team_members_idx" ON "_pages_v_blocks_team_rels" USING btree ("team_members_id");
  `);
}
