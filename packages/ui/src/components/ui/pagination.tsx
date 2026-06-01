"use client";

import { mergeProps } from "@base-ui/react/merge-props";
import { useRender } from "@base-ui/react/use-render";
import { CaretLeft, CaretRight, DotsThree } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import type * as React from "react";

function Pagination({ className, ...props }: React.ComponentProps<"nav">) {
	return (
		<nav
			aria-label="pagination"
			className={cn("mx-auto flex w-full justify-center", className)}
			data-slot="pagination"
			{...props}
		/>
	);
}

function PaginationContent({
	className,
	...props
}: React.ComponentProps<"ul">) {
	return (
		<ul
			className={cn("flex flex-row items-center gap-0.5", className)}
			data-slot="pagination-content"
			{...props}
		/>
	);
}

function PaginationItem({ ...props }: React.ComponentProps<"li">) {
	return <li data-slot="pagination-item" {...props} />;
}

type PaginationLinkProps = {
	isActive?: boolean;
} & useRender.ComponentProps<"a">;

function PaginationLink({
	className,
	isActive,
	render,
	...props
}: PaginationLinkProps) {
	const isDisabled =
		props["aria-disabled"] === true || props["aria-disabled"] === "true";
	const defaultProps = {
		"aria-current": isActive ? ("page" as const) : undefined,
		className: cn(
			"inline-flex h-7 min-w-7 items-center justify-center rounded-md px-2 text-xs font-medium tabular-nums outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 transition-colors",
			isDisabled
				? "pointer-events-none opacity-50"
				: isActive
					? "bg-muted text-foreground"
					: "text-muted-foreground hover:bg-muted/50 hover:text-foreground",
			className,
		),
		"data-active": isActive,
		"data-slot": "pagination-link",
	};

	return useRender({
		defaultTagName: "a",
		props: mergeProps<"a">(defaultProps, props),
		render,
	});
}

function PaginationPrevious({
	className,
	...props
}: React.ComponentProps<typeof PaginationLink>) {
	return (
		<PaginationLink aria-label="Previous page" className={className} {...props}>
			<CaretLeft className="size-3.5" />
		</PaginationLink>
	);
}

function PaginationNext({
	className,
	...props
}: React.ComponentProps<typeof PaginationLink>) {
	return (
		<PaginationLink aria-label="Next page" className={className} {...props}>
			<CaretRight className="size-3.5" />
		</PaginationLink>
	);
}

function PaginationEllipsis({
	className,
	...props
}: React.ComponentProps<"span">) {
	return (
		<span
			aria-hidden
			className={cn(
				"inline-flex h-7 min-w-7 items-center justify-center text-muted-foreground",
				className,
			)}
			data-slot="pagination-ellipsis"
			{...props}
		>
			<DotsThree className="size-4" />
			<span className="sr-only">More pages</span>
		</span>
	);
}

export {
	Pagination,
	PaginationContent,
	PaginationLink,
	PaginationItem,
	PaginationPrevious,
	PaginationNext,
	PaginationEllipsis,
};
