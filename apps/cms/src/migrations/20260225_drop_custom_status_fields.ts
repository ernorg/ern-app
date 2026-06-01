import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

export async function up({ db }: MigrateUpArgs): Promise<void> {
	// Drop custom status and published_at columns from pages
	await db.execute(sql`
    ALTER TABLE "pages" DROP COLUMN IF EXISTS "status";
    ALTER TABLE "pages" DROP COLUMN IF EXISTS "published_at";

    -- Drop from pages version table
    ALTER TABLE "_pages_v" DROP COLUMN IF EXISTS "version_status";
    ALTER TABLE "_pages_v" DROP COLUMN IF EXISTS "version_published_at";

    -- Drop custom status and published_at columns from blog_posts
    ALTER TABLE "blog_posts" DROP COLUMN IF EXISTS "status";
    ALTER TABLE "blog_posts" DROP COLUMN IF EXISTS "published_at";

    -- Drop from blog_posts version table
    ALTER TABLE "_blog_posts_v" DROP COLUMN IF EXISTS "version_status";
    ALTER TABLE "_blog_posts_v" DROP COLUMN IF EXISTS "version_published_at";

    -- NOTE: Do NOT drop enum types (enum_pages_status, enum_blog_posts_status, etc.)
    -- because they are shared by the _status columns that Payload manages.
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	// Restore dropped columns (enum types still exist, shared with _status columns)
	await db.execute(sql`
    -- Restore columns on pages
    ALTER TABLE "pages" ADD COLUMN "status" "enum_pages_status" DEFAULT 'draft';
    ALTER TABLE "pages" ADD COLUMN "published_at" timestamp(3) with time zone;

    ALTER TABLE "_pages_v" ADD COLUMN "version_status" "enum__pages_v_version_status" DEFAULT 'draft';
    ALTER TABLE "_pages_v" ADD COLUMN "version_published_at" timestamp(3) with time zone;

    -- Restore columns on blog_posts
    ALTER TABLE "blog_posts" ADD COLUMN "status" "enum_blog_posts_status" DEFAULT 'draft';
    ALTER TABLE "blog_posts" ADD COLUMN "published_at" timestamp(3) with time zone;

    ALTER TABLE "_blog_posts_v" ADD COLUMN "version_status" "enum__blog_posts_v_version_status" DEFAULT 'draft';
    ALTER TABLE "_blog_posts_v" ADD COLUMN "version_published_at" timestamp(3) with time zone;
  `);
}
