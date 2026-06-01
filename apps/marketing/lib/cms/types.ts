import type { SerializedEditorState } from "lexical";
import type { SupportedLocale } from "shared";

export type Locale = SupportedLocale;

export interface Media {
	id: number;
	alt: string;
	url?: string | null;
	thumbnailURL?: string | null;
	filename?: string | null;
	mimeType?: string | null;
	filesize?: number | null;
	width?: number | null;
	height?: number | null;
}

export interface User {
	id: number;
	name?: string | null;
	email: string;
}

export interface BlogCategory {
	id: number;
	name: string;
	slug: string;
	description?: string | null;
	tone?:
		| "primary"
		| "emerald"
		| "blue"
		| "graphite"
		| "violet"
		| "amber"
		| "rose"
		| null;
	updatedAt: string;
	createdAt: string;
}

export interface BlogPost {
	id: number;
	title: string;
	slug: string;
	excerpt?: string | null;
	featuredImage?: Media | number | null;
	category?: BlogCategory | number | null;
	author?: User | number | null;
	content: SerializedEditorState;
	meta?: {
		title?: string | null;
		description?: string | null;
		image?: Media | number | null;
		keywords?: string | null;
	};
	readingTime?: number | null;
	updatedAt: string;
	createdAt: string;
}

export type LegalDocType =
	| "terms"
	| "privacy"
	| "cookies"
	| "aml"
	| "risk"
	| "refund"
	| "other";

export interface LegalDoc {
	id: number;
	title: string;
	slug: string;
	type: LegalDocType;
	version: string;
	effectiveDate: string;
	summary?: string | null;
	content: SerializedEditorState;
	meta?: {
		title?: string | null;
		description?: string | null;
	};
	updatedAt: string;
	createdAt: string;
}

export interface PaginatedDocs<T> {
	docs: T[];
	totalDocs: number;
	limit: number;
	totalPages: number;
	page: number;
	pagingCounter: number;
	hasPrevPage: boolean;
	hasNextPage: boolean;
	prevPage: number | null;
	nextPage: number | null;
}

export function isMedia(
	value: Media | number | null | undefined,
): value is Media {
	return value !== null && value !== undefined && typeof value === "object";
}

export function isBlogCategory(
	value: BlogCategory | number | null | undefined,
): value is BlogCategory {
	return value !== null && value !== undefined && typeof value === "object";
}

export function isUser(value: User | number | null | undefined): value is User {
	return value !== null && value !== undefined && typeof value === "object";
}

export interface TeamMember {
	id: number;
	name: string;
	role: string;
	photo: Media | number;
	updatedAt: string;
	createdAt: string;
}

export interface TeamBlock {
	blockType: "team";
	members: (TeamMember | number)[];
}

export interface Page {
	id: number;
	title: string;
	slug: string;
	layout: (TeamBlock | Record<string, unknown>)[];
	updatedAt: string;
	createdAt: string;
}

export function isTeamMember(
	value: TeamMember | number | null | undefined,
): value is TeamMember {
	return value !== null && value !== undefined && typeof value === "object";
}

export function isTeamBlock(
	block: Record<string, unknown> | TeamBlock,
): block is TeamBlock {
	return "blockType" in block && block.blockType === "team";
}
