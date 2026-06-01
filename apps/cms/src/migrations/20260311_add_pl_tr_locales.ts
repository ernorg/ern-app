import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

/**
 * Add Polish (pl) and Turkish (tr) locale values to all locale enum types.
 *
 * ALTER TYPE ... ADD VALUE is not transactional in Postgres < 12, but is safe
 * in Postgres 12+ (which we run). Each ADD VALUE is idempotent-safe via
 * IF NOT EXISTS.
 */
export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    ALTER TYPE "public"."_locales" ADD VALUE IF NOT EXISTS 'pl' BEFORE 'ar';
    ALTER TYPE "public"."_locales" ADD VALUE IF NOT EXISTS 'tr' BEFORE 'ar';

    ALTER TYPE "public"."enum__pages_v_published_locale" ADD VALUE IF NOT EXISTS 'pl' BEFORE 'ar';
    ALTER TYPE "public"."enum__pages_v_published_locale" ADD VALUE IF NOT EXISTS 'tr' BEFORE 'ar';

    ALTER TYPE "public"."enum__blog_posts_v_published_locale" ADD VALUE IF NOT EXISTS 'pl' BEFORE 'ar';
    ALTER TYPE "public"."enum__blog_posts_v_published_locale" ADD VALUE IF NOT EXISTS 'tr' BEFORE 'ar';

    ALTER TYPE "public"."enum__legal_docs_v_published_locale" ADD VALUE IF NOT EXISTS 'pl' BEFORE 'ar';
    ALTER TYPE "public"."enum__legal_docs_v_published_locale" ADD VALUE IF NOT EXISTS 'tr' BEFORE 'ar';
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	// Postgres does not support DROP VALUE from enums.
	// To roll back, use the enum-swap pattern from 20260224_fix_locale_enums.
	// In practice, unused enum values are harmless — no data cleanup needed.
	console.warn(
		"down() is a no-op: Postgres cannot DROP enum values. " +
			"pl/tr values will remain in enum types but are unused if removed from LOCALE_REGISTRY.",
	);
}
