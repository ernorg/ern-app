import { createHash, timingSafeEqual } from "node:crypto";
import { revalidateTag } from "next/cache";
import { NextResponse } from "next/server";
import { env } from "@/env";
import { defaultLocale, isValidLocale } from "@/lib/i18n";

const ALLOWED_TAGS = new Set([
	"blog-posts",
	"blog-categories",
	"legal-docs",
	"legal-doc-terms",
	"legal-doc-privacy",
	"legal-doc-cookies",
	"legal-doc-aml",
	"legal-doc-risk",
	"legal-doc-refund",
	"legal-doc-other",
]);

function resolveSecret(request: Request): string {
	const fromHeader = request.headers.get("x-revalidation-secret");
	if (fromHeader) {
		return fromHeader;
	}

	return "";
}

export async function POST(request: Request) {
	if (!env.MARKETING_REVALIDATION_SECRET) {
		return NextResponse.json(
			{ error: "MARKETING_REVALIDATION_SECRET is not configured" },
			{ status: 500 },
		);
	}

	const secret = resolveSecret(request);
	const actual = createHash("sha256").update(secret).digest();
	const expected = createHash("sha256")
		.update(env.MARKETING_REVALIDATION_SECRET)
		.digest();
	if (!timingSafeEqual(actual, expected)) {
		return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
	}

	const url = new URL(request.url);
	const revalidatedTags: string[] = [];

	// Revalidate locale-specific i18n tags
	const requestedLocale = url.searchParams.get("locale");
	if (requestedLocale) {
		if (!isValidLocale(requestedLocale)) {
			return NextResponse.json({ error: "Invalid locale" }, { status: 400 });
		}
		revalidateTag(`i18n:${requestedLocale}`, "max");
		revalidatedTags.push(`i18n:${requestedLocale}`);
	}

	// Revalidate CMS collection tags
	const tags = url.searchParams.getAll("tag");
	for (const tag of tags) {
		if (ALLOWED_TAGS.has(tag)) {
			revalidateTag(tag, "max");
			revalidatedTags.push(tag);
		}
	}

	// Default: revalidate default locale if nothing else was specified
	if (revalidatedTags.length === 0) {
		revalidateTag(`i18n:${defaultLocale}`, "max");
		revalidatedTags.push(`i18n:${defaultLocale}`);
	}

	return NextResponse.json({ revalidated: true, tags: revalidatedTags });
}
