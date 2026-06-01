import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    -- Add missing prefix column to media (required by S3 storage plugin)
    ALTER TABLE "media" ADD COLUMN IF NOT EXISTS "prefix" varchar;

    -- Drop blog_posts blocks tables
    DROP TABLE IF EXISTS "blog_posts_blocks_content_locales" CASCADE;
    DROP TABLE IF EXISTS "blog_posts_blocks_content" CASCADE;
    DROP TABLE IF EXISTS "blog_posts_blocks_cta_locales" CASCADE;
    DROP TABLE IF EXISTS "blog_posts_blocks_cta" CASCADE;

    -- Drop _blog_posts_v (versioned) blocks tables
    DROP TABLE IF EXISTS "_blog_posts_v_blocks_content_locales" CASCADE;
    DROP TABLE IF EXISTS "_blog_posts_v_blocks_content" CASCADE;
    DROP TABLE IF EXISTS "_blog_posts_v_blocks_cta_locales" CASCADE;
    DROP TABLE IF EXISTS "_blog_posts_v_blocks_cta" CASCADE;

    -- Drop blog_posts blocks enums
    DROP TYPE IF EXISTS "enum_blog_posts_blocks_content_width";
    DROP TYPE IF EXISTS "enum_blog_posts_blocks_content_alignment";
    DROP TYPE IF EXISTS "enum_blog_posts_blocks_cta_primary_button_variant";
    DROP TYPE IF EXISTS "enum_blog_posts_blocks_cta_background";

    -- Drop _blog_posts_v blocks enums
    DROP TYPE IF EXISTS "enum__blog_posts_v_blocks_content_width";
    DROP TYPE IF EXISTS "enum__blog_posts_v_blocks_content_alignment";
    DROP TYPE IF EXISTS "enum__blog_posts_v_blocks_cta_primary_button_variant";
    DROP TYPE IF EXISTS "enum__blog_posts_v_blocks_cta_background";
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	// Recreating blocks is complex - run payload migrate:fresh if needed
	console.warn(
		"Down migration for blog_posts blocks removal not implemented. Use payload migrate:fresh to recreate.",
	);
}
