import { env } from "@/env";
import type {
	BlogCategory,
	BlogPost,
	LegalDoc,
	LegalDocType,
	Locale,
	Page,
	PaginatedDocs,
} from "./types";

const CMS_API_URL = env.CMS_API_URL;

interface FetchOptions {
	revalidate?: number;
	tags?: string[];
}

async function fetchFromCMS<T>(
	endpoint: string,
	options: FetchOptions = {},
): Promise<T> {
	const { revalidate = 60, tags } = options;

	const response = await fetch(`${CMS_API_URL}${endpoint}`, {
		next: {
			revalidate,
			tags,
		},
	});

	if (!response.ok) {
		throw new Error(`CMS API error: ${response.status} ${response.statusText}`);
	}

	return response.json() as Promise<T>;
}

export async function getBlogPosts(options: {
	locale?: Locale;
	page?: number;
	limit?: number;
	categorySlug?: string;
}): Promise<PaginatedDocs<BlogPost>> {
	const { locale = "en", page = 1, limit = 10, categorySlug } = options;

	const params = new URLSearchParams({
		draft: "false",
		locale,
		depth: "2",
		page: page.toString(),
		limit: limit.toString(),
		sort: "-createdAt",
	});

	if (categorySlug) {
		params.append("where[category.slug][equals]", categorySlug);
	}

	return fetchFromCMS<PaginatedDocs<BlogPost>>(
		`/api/blog-posts?${params.toString()}`,
		{
			revalidate: 60,
			tags: ["blog-posts"],
		},
	);
}

export async function getBlogPost(
	slug: string,
	locale: Locale = "en",
): Promise<BlogPost | null> {
	const params = new URLSearchParams({
		"where[slug][equals]": slug,
		draft: "false",
		locale,
		depth: "2",
		limit: "1",
	});

	const response = await fetchFromCMS<PaginatedDocs<BlogPost>>(
		`/api/blog-posts?${params.toString()}`,
		{
			revalidate: 60,
			tags: ["blog-posts", `blog-post-${slug}`],
		},
	);

	return response.docs[0] ?? null;
}

export async function getBlogCategories(
	locale: Locale = "en",
): Promise<BlogCategory[]> {
	const params = new URLSearchParams({
		locale,
		depth: "0",
		limit: "100",
	});

	const response = await fetchFromCMS<PaginatedDocs<BlogCategory>>(
		`/api/blog-categories?${params.toString()}`,
		{
			revalidate: 300,
			tags: ["blog-categories"],
		},
	);

	return response.docs;
}

export async function getRelatedPosts(
	categoryId: number,
	excludeId: number,
	locale: Locale = "en",
	limit = 3,
): Promise<BlogPost[]> {
	const params = new URLSearchParams({
		draft: "false",
		"where[category][equals]": categoryId.toString(),
		"where[id][not_equals]": excludeId.toString(),
		locale,
		depth: "2",
		limit: limit.toString(),
		sort: "-createdAt",
	});

	const response = await fetchFromCMS<PaginatedDocs<BlogPost>>(
		`/api/blog-posts?${params.toString()}`,
		{
			revalidate: 60,
			tags: ["blog-posts"],
		},
	);

	return response.docs;
}

export async function getLegalDocByType(
	type: LegalDocType,
	locale: Locale = "en",
): Promise<LegalDoc | null> {
	const params = new URLSearchParams({
		"where[type][equals]": type,
		locale,
		depth: "1",
		limit: "1",
		sort: "-effectiveDate",
		draft: "false",
	});

	const response = await fetchFromCMS<PaginatedDocs<LegalDoc>>(
		`/api/legal-docs?${params.toString()}`,
		{
			revalidate: 300,
			tags: ["legal-docs", `legal-doc-${type}`],
		},
	);

	return response.docs[0] ?? null;
}

export async function getPageBySlug(
	slug: string,
	locale: Locale = "en",
): Promise<Page | null> {
	const params = new URLSearchParams({
		"where[slug][equals]": slug,
		draft: "false",
		locale,
		depth: "2",
		limit: "1",
	});

	const response = await fetchFromCMS<PaginatedDocs<Page>>(
		`/api/pages?${params.toString()}`,
		{
			revalidate: 60,
			tags: ["pages", `page-${slug}`],
		},
	);

	return response.docs[0] ?? null;
}
