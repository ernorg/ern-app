import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    -- Create team_members collection table
    CREATE TABLE "team_members" (
      "id" serial PRIMARY KEY NOT NULL,
      "name" varchar NOT NULL,
      "photo_id" integer,
      "updated_at" timestamp(3) with time zone DEFAULT now() NOT NULL,
      "created_at" timestamp(3) with time zone DEFAULT now() NOT NULL
    );

    -- Create team_members locales table (for localized 'role' field)
    CREATE TABLE "team_members_locales" (
      "role" varchar NOT NULL,
      "id" serial PRIMARY KEY NOT NULL,
      "_locale" "_locales" NOT NULL,
      "_parent_id" integer NOT NULL
    );

    -- Create pages team block table (for the 'team' block in pages layout)
    CREATE TABLE "pages_blocks_team" (
      "_order" integer NOT NULL,
      "_parent_id" integer NOT NULL,
      "_path" text NOT NULL,
      "id" varchar PRIMARY KEY NOT NULL,
      "block_name" varchar
    );

    -- Create versioned pages team block table
    CREATE TABLE "_pages_v_blocks_team" (
      "_order" integer NOT NULL,
      "_parent_id" integer NOT NULL,
      "_path" text NOT NULL,
      "id" serial PRIMARY KEY NOT NULL,
      "_uuid" varchar,
      "block_name" varchar
    );

    -- Create relationship table for team block members (hasMany)
    CREATE TABLE "pages_blocks_team_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" varchar NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    -- Create versioned relationship table for team block members (hasMany)
    CREATE TABLE "_pages_v_blocks_team_rels" (
      "id" serial PRIMARY KEY NOT NULL,
      "order" integer,
      "parent_id" integer NOT NULL,
      "path" varchar NOT NULL,
      "team_members_id" integer
    );

    -- Foreign keys for team_members
    ALTER TABLE "team_members" ADD CONSTRAINT "team_members_photo_id_media_id_fk"
      FOREIGN KEY ("photo_id") REFERENCES "media"("id") ON DELETE SET NULL;

    -- Foreign keys for team_members_locales
    ALTER TABLE "team_members_locales" ADD CONSTRAINT "team_members_locales_parent_id_fk"
      FOREIGN KEY ("_parent_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Foreign keys for pages_blocks_team
    ALTER TABLE "pages_blocks_team" ADD CONSTRAINT "pages_blocks_team_parent_id_fk"
      FOREIGN KEY ("_parent_id") REFERENCES "pages"("id") ON DELETE CASCADE;

    -- Foreign keys for _pages_v_blocks_team
    ALTER TABLE "_pages_v_blocks_team" ADD CONSTRAINT "_pages_v_blocks_team_parent_id_fk"
      FOREIGN KEY ("_parent_id") REFERENCES "_pages_v"("id") ON DELETE CASCADE;

    -- Foreign keys for pages_blocks_team_rels
    ALTER TABLE "pages_blocks_team_rels" ADD CONSTRAINT "pages_blocks_team_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "pages_blocks_team"("id") ON DELETE CASCADE;
    ALTER TABLE "pages_blocks_team_rels" ADD CONSTRAINT "pages_blocks_team_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Foreign keys for _pages_v_blocks_team_rels
    ALTER TABLE "_pages_v_blocks_team_rels" ADD CONSTRAINT "_pages_v_blocks_team_rels_parent_fk"
      FOREIGN KEY ("parent_id") REFERENCES "_pages_v_blocks_team"("id") ON DELETE CASCADE;
    ALTER TABLE "_pages_v_blocks_team_rels" ADD CONSTRAINT "_pages_v_blocks_team_rels_team_members_fk"
      FOREIGN KEY ("team_members_id") REFERENCES "team_members"("id") ON DELETE CASCADE;

    -- Indexes for team_members
    CREATE INDEX "team_members_photo_idx" ON "team_members" USING btree ("photo_id");
    CREATE INDEX "team_members_updated_at_idx" ON "team_members" USING btree ("updated_at");
    CREATE INDEX "team_members_created_at_idx" ON "team_members" USING btree ("created_at");

    -- Indexes for team_members_locales
    CREATE UNIQUE INDEX "team_members_locales_locale_parent_id_unique"
      ON "team_members_locales" USING btree ("_locale", "_parent_id");

    -- Indexes for pages_blocks_team
    CREATE INDEX "pages_blocks_team_order_idx" ON "pages_blocks_team" USING btree ("_order");
    CREATE INDEX "pages_blocks_team_parent_id_idx" ON "pages_blocks_team" USING btree ("_parent_id");
    CREATE INDEX "pages_blocks_team_path_idx" ON "pages_blocks_team" USING btree ("_path");

    -- Indexes for _pages_v_blocks_team
    CREATE INDEX "_pages_v_blocks_team_order_idx" ON "_pages_v_blocks_team" USING btree ("_order");
    CREATE INDEX "_pages_v_blocks_team_parent_id_idx" ON "_pages_v_blocks_team" USING btree ("_parent_id");
    CREATE INDEX "_pages_v_blocks_team_path_idx" ON "_pages_v_blocks_team" USING btree ("_path");

    -- Indexes for pages_blocks_team_rels
    CREATE INDEX "pages_blocks_team_rels_order_idx" ON "pages_blocks_team_rels" USING btree ("order");
    CREATE INDEX "pages_blocks_team_rels_parent_idx" ON "pages_blocks_team_rels" USING btree ("parent_id");
    CREATE INDEX "pages_blocks_team_rels_path_idx" ON "pages_blocks_team_rels" USING btree ("path");
    CREATE INDEX "pages_blocks_team_rels_team_members_idx" ON "pages_blocks_team_rels" USING btree ("team_members_id");

    -- Indexes for _pages_v_blocks_team_rels
    CREATE INDEX "_pages_v_blocks_team_rels_order_idx" ON "_pages_v_blocks_team_rels" USING btree ("order");
    CREATE INDEX "_pages_v_blocks_team_rels_parent_idx" ON "_pages_v_blocks_team_rels" USING btree ("parent_id");
    CREATE INDEX "_pages_v_blocks_team_rels_path_idx" ON "_pages_v_blocks_team_rels" USING btree ("path");
    CREATE INDEX "_pages_v_blocks_team_rels_team_members_idx" ON "_pages_v_blocks_team_rels" USING btree ("team_members_id");
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	await db.execute(sql`
    DROP TABLE IF EXISTS "_pages_v_blocks_team_rels" CASCADE;
    DROP TABLE IF EXISTS "pages_blocks_team_rels" CASCADE;
    DROP TABLE IF EXISTS "_pages_v_blocks_team" CASCADE;
    DROP TABLE IF EXISTS "pages_blocks_team" CASCADE;
    DROP TABLE IF EXISTS "team_members_locales" CASCADE;
    DROP TABLE IF EXISTS "team_members" CASCADE;
  `);
}
