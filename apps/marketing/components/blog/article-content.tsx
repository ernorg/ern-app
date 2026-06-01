"use client";

import {
	type JSXConvertersFunction,
	RichText,
} from "@payloadcms/richtext-lexical/react";
import type { SerializedEditorState } from "lexical";
import Image from "next/image";
import Link from "next/link";
import { resolveMediaUrl } from "@/lib/cms/media";
import { cn } from "@/lib/utils";

interface ArticleContentProps {
	content: SerializedEditorState;
	className?: string;
}

const converters: JSXConvertersFunction = ({ defaultConverters }) => ({
	...defaultConverters,

	linebreak: () => {
		return <br />;
	},

	horizontalrule: () => {
		return <hr className="my-12 border-border" />;
	},

	heading: ({ node, nodesToJSX }) => {
		const Tag = node.tag as "h1" | "h2" | "h3" | "h4" | "h5" | "h6";
		const id = node.children
			?.map((child) => {
				if ("text" in child && typeof child.text === "string") {
					return child.text;
				}
				return "";
			})
			.join("")
			.toLowerCase()
			.replace(/[^a-z0-9]+/g, "-")
			.replace(/(^-|-$)/g, "");

		const headingStyles: Record<string, string> = {
			h1: "font-display text-3xl md:text-4xl font-medium tracking-tight mt-16 mb-6 first:mt-0",
			h2: "font-display text-2xl md:text-3xl font-medium tracking-tight mt-14 mb-5 first:mt-0 scroll-mt-24",
			h3: "font-display text-xl md:text-2xl font-medium tracking-tight mt-12 mb-4 first:mt-0 scroll-mt-24",
			h4: "font-display text-lg md:text-xl font-medium tracking-tight mt-10 mb-3 first:mt-0 scroll-mt-24",
			h5: "font-display text-base md:text-lg font-medium tracking-tight mt-8 mb-3 first:mt-0",
			h6: "font-display text-base font-medium tracking-tight mt-6 mb-2 first:mt-0",
		};

		return (
			<Tag className={headingStyles[Tag]} id={id}>
				{nodesToJSX({ nodes: node.children })}
			</Tag>
		);
	},

	paragraph: ({ node, nodesToJSX }) => {
		const firstChild = node.children?.[0];
		const isEmpty =
			!node.children ||
			node.children.length === 0 ||
			(node.children.length === 1 &&
				firstChild?.type === "text" &&
				"text" in firstChild &&
				!firstChild.text);

		if (isEmpty) {
			return <div className="h-6" />;
		}

		return (
			<p className="mb-7 text-foreground/90 text-lg leading-[1.8] last:mb-0">
				{nodesToJSX({ nodes: node.children })}
			</p>
		);
	},

	list: ({ node, nodesToJSX }) => {
		const Tag = node.listType === "number" ? "ol" : "ul";
		const listStyles =
			node.listType === "number"
				? "list-decimal marker:text-muted-foreground"
				: "list-disc marker:text-primary/60";

		return (
			<Tag className={cn("mb-7 ml-6 space-y-3", listStyles)}>
				{nodesToJSX({ nodes: node.children })}
			</Tag>
		);
	},

	listitem: ({ node, nodesToJSX }) => {
		return (
			<li className="pl-2 text-foreground/90 text-lg leading-[1.8]">
				{nodesToJSX({ nodes: node.children })}
			</li>
		);
	},

	link: ({ node, nodesToJSX }) => {
		const isExternal =
			node.fields?.url?.startsWith("http") ||
			node.fields?.url?.startsWith("//");
		const href = node.fields?.url || "#";

		if (isExternal) {
			return (
				<a
					className="text-primary underline decoration-primary/30 underline-offset-4 transition-colors hover:decoration-primary"
					href={href}
					rel="noopener noreferrer"
					target="_blank"
				>
					{nodesToJSX({ nodes: node.children })}
				</a>
			);
		}

		return (
			<Link
				className="text-primary underline decoration-primary/30 underline-offset-4 transition-colors hover:decoration-primary"
				href={href}
			>
				{nodesToJSX({ nodes: node.children })}
			</Link>
		);
	},

	quote: ({ node, nodesToJSX }) => {
		return (
			<blockquote className="my-10 border-primary/40 border-l-2 pl-6 text-lg text-muted-foreground italic">
				{nodesToJSX({ nodes: node.children })}
			</blockquote>
		);
	},

	upload: ({ node }) => {
		const upload = node.value;
		if (!upload || typeof upload !== "object") {
			return null;
		}

		const { url, alt, width, height } = upload as {
			url?: string;
			alt?: string;
			width?: number;
			height?: number;
		};

		if (!url) {
			return null;
		}

		return (
			<figure className="my-10">
				<div className="relative overflow-hidden rounded-lg">
					<Image
						alt={alt || ""}
						className="w-full object-cover"
						height={height || 450}
						sizes="(max-width: 768px) 100vw, 768px"
						src={resolveMediaUrl(url)}
						width={width || 800}
					/>
				</div>
				{alt && (
					<figcaption className="mt-4 text-center text-muted-foreground text-sm">
						{alt}
					</figcaption>
				)}
			</figure>
		);
	},
});

export function ArticleContent({ content, className }: ArticleContentProps) {
	return (
		<article
			className={cn(
				"mx-auto max-w-3xl",
				"[&_pre]:my-8 [&_pre]:overflow-x-auto [&_pre]:rounded-lg [&_pre]:bg-muted [&_pre]:p-5",
				"[&_code]:rounded [&_code]:bg-muted [&_code]:px-1.5 [&_code]:py-0.5 [&_code]:font-mono [&_code]:text-[0.9em]",
				"[&_pre_code]:bg-transparent [&_pre_code]:p-0",
				"[&_strong]:font-semibold [&_strong]:text-foreground",
				"[&_em]:italic",
				className,
			)}
		>
			<RichText converters={converters} data={content} disableContainer />
		</article>
	);
}
