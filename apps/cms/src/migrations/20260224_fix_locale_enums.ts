import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

/**
 * Fix locale enums: replace stale 'pt' with 'pt-pt'/'pt-br', remove dropped 'tr'/'vi'.
 *
 * Postgres doesn't support ALTER TYPE ... DROP VALUE, so we:
 * 1. Create new enum types with correct values
 * 2. Delete rows with dropped locale values (tr, vi)
 * 3. ALTER columns to use new enum, mapping pt → pt-pt in the USING clause
 * 4. Drop old enums, rename new → original names
 */
export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    -- 1. Create new enum types with correct values
    CREATE TYPE "public"."_locales_new" AS ENUM('en', 'es', 'pt-pt', 'pt-br', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar');
    CREATE TYPE "public"."enum__pages_v_published_locale_new" AS ENUM('en', 'es', 'pt-pt', 'pt-br', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar');
    CREATE TYPE "public"."enum__blog_posts_v_published_locale_new" AS ENUM('en', 'es', 'pt-pt', 'pt-br', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar');
    CREATE TYPE "public"."enum__legal_docs_v_published_locale_new" AS ENUM('en', 'es', 'pt-pt', 'pt-br', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar');

    -- 2. Delete orphaned rows for dropped locales (tr, vi)
    DELETE FROM "media_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "pages_blocks_hero_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "pages_blocks_content_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "pages_blocks_cta_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "pages_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_pages_v_blocks_hero_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_pages_v_blocks_content_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_pages_v_blocks_cta_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_pages_v_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "blog_posts_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_blog_posts_v_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "blog_categories_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "legal_docs_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_legal_docs_v_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "team_members_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "search_locales" WHERE "_locale" IN ('tr', 'vi');
    DELETE FROM "_pages_v" WHERE "published_locale" IN ('tr', 'vi');
    DELETE FROM "_blog_posts_v" WHERE "published_locale" IN ('tr', 'vi');
    DELETE FROM "_legal_docs_v" WHERE "published_locale" IN ('tr', 'vi');

    -- 3. Swap _locale columns to new enum, mapping pt → pt-pt via USING CASE
    ALTER TABLE "media_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "pages_blocks_hero_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "pages_blocks_content_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "pages_blocks_cta_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "pages_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_pages_v_blocks_hero_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_pages_v_blocks_content_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_pages_v_blocks_cta_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_pages_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "blog_posts_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_blog_posts_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "blog_categories_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "legal_docs_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "_legal_docs_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "team_members_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";
    ALTER TABLE "search_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_new" USING (CASE WHEN "_locale"::text = 'pt' THEN 'pt-pt' ELSE "_locale"::text END)::"public"."_locales_new";

    -- 4. Swap published_locale columns, mapping pt → pt-pt
    ALTER TABLE "_pages_v" ALTER COLUMN "published_locale" TYPE "public"."enum__pages_v_published_locale_new" USING (CASE WHEN "published_locale"::text = 'pt' THEN 'pt-pt' ELSE "published_locale"::text END)::"public"."enum__pages_v_published_locale_new";
    ALTER TABLE "_blog_posts_v" ALTER COLUMN "published_locale" TYPE "public"."enum__blog_posts_v_published_locale_new" USING (CASE WHEN "published_locale"::text = 'pt' THEN 'pt-pt' ELSE "published_locale"::text END)::"public"."enum__blog_posts_v_published_locale_new";
    ALTER TABLE "_legal_docs_v" ALTER COLUMN "published_locale" TYPE "public"."enum__legal_docs_v_published_locale_new" USING (CASE WHEN "published_locale"::text = 'pt' THEN 'pt-pt' ELSE "published_locale"::text END)::"public"."enum__legal_docs_v_published_locale_new";

    -- 5. Drop old enums, rename new → original names
    DROP TYPE "public"."_locales";
    ALTER TYPE "public"."_locales_new" RENAME TO "_locales";

    DROP TYPE "public"."enum__pages_v_published_locale";
    ALTER TYPE "public"."enum__pages_v_published_locale_new" RENAME TO "enum__pages_v_published_locale";

    DROP TYPE "public"."enum__blog_posts_v_published_locale";
    ALTER TYPE "public"."enum__blog_posts_v_published_locale_new" RENAME TO "enum__blog_posts_v_published_locale";

    DROP TYPE "public"."enum__legal_docs_v_published_locale";
    ALTER TYPE "public"."enum__legal_docs_v_published_locale_new" RENAME TO "enum__legal_docs_v_published_locale";
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	await db.execute(sql`
    -- Reverse: recreate old enums with pt, tr, vi and swap back
    CREATE TYPE "public"."_locales_old" AS ENUM('en', 'es', 'pt', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar', 'tr', 'vi');
    CREATE TYPE "public"."enum__pages_v_published_locale_old" AS ENUM('en', 'es', 'pt', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar', 'tr', 'vi');
    CREATE TYPE "public"."enum__blog_posts_v_published_locale_old" AS ENUM('en', 'es', 'pt', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar', 'tr', 'vi');
    CREATE TYPE "public"."enum__legal_docs_v_published_locale_old" AS ENUM('en', 'es', 'pt', 'fr', 'de', 'it', 'ja', 'ko', 'zh', 'ar', 'tr', 'vi');

    -- Swap columns back, mapping pt-pt/pt-br → pt.
    -- NOTE: This is a lossy rollback. Any pt-br content created after up()
    -- cannot be distinguished from pt-pt and will be merged into 'pt'.
    ALTER TABLE "media_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "pages_blocks_hero_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "pages_blocks_content_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "pages_blocks_cta_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "pages_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_pages_v_blocks_hero_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_pages_v_blocks_content_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_pages_v_blocks_cta_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_pages_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "blog_posts_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_blog_posts_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "blog_categories_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "legal_docs_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "_legal_docs_v_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "team_members_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";
    ALTER TABLE "search_locales" ALTER COLUMN "_locale" TYPE "public"."_locales_old" USING (CASE WHEN "_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "_locale"::text END)::"public"."_locales_old";

    ALTER TABLE "_pages_v" ALTER COLUMN "published_locale" TYPE "public"."enum__pages_v_published_locale_old" USING (CASE WHEN "published_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "published_locale"::text END)::"public"."enum__pages_v_published_locale_old";
    ALTER TABLE "_blog_posts_v" ALTER COLUMN "published_locale" TYPE "public"."enum__blog_posts_v_published_locale_old" USING (CASE WHEN "published_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "published_locale"::text END)::"public"."enum__blog_posts_v_published_locale_old";
    ALTER TABLE "_legal_docs_v" ALTER COLUMN "published_locale" TYPE "public"."enum__legal_docs_v_published_locale_old" USING (CASE WHEN "published_locale"::text IN ('pt-pt', 'pt-br') THEN 'pt' ELSE "published_locale"::text END)::"public"."enum__legal_docs_v_published_locale_old";

    -- Drop new enums, rename old → original names
    DROP TYPE "public"."_locales";
    ALTER TYPE "public"."_locales_old" RENAME TO "_locales";

    DROP TYPE "public"."enum__pages_v_published_locale";
    ALTER TYPE "public"."enum__pages_v_published_locale_old" RENAME TO "enum__pages_v_published_locale";

    DROP TYPE "public"."enum__blog_posts_v_published_locale";
    ALTER TYPE "public"."enum__blog_posts_v_published_locale_old" RENAME TO "enum__blog_posts_v_published_locale";

    DROP TYPE "public"."enum__legal_docs_v_published_locale";
    ALTER TYPE "public"."enum__legal_docs_v_published_locale_old" RENAME TO "enum__legal_docs_v_published_locale";
  `);
}
