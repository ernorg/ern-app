"use client";

import { mergeProps } from "@base-ui/react/merge-props";
import { useRender } from "@base-ui/react/use-render";
import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const badgeVariants = cva(
	"relative inline-flex shrink-0 items-center justify-center gap-1 whitespace-nowrap rounded-full font-medium tracking-wide outline-none transition-shadow h-6.5 min-w-6.5 px-2.5 text-base sm:h-5.5 sm:min-w-5.5 sm:px-2 sm:text-xs focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-background disabled:pointer-events-none disabled:opacity-64 [&_svg:not([class*='opacity-'])]:opacity-80 [&_svg:not([class*='size-'])]:size-3.5 sm:[&_svg:not([class*='size-'])]:size-3 [&_svg]:pointer-events-none [&_svg]:shrink-0 [button,a&]:cursor-pointer [button,a&]:pointer-coarse:after:absolute [button,a&]:pointer-coarse:after:size-full [button,a&]:pointer-coarse:after:min-h-11 [button,a&]:pointer-coarse:after:min-w-11",
	{
		defaultVariants: {
			variant: "default",
		},
		variants: {
			variant: {
				default: "bg-primary/10 text-primary [button,a&]:hover:bg-primary/15",
				destructive:
					"bg-destructive text-white [button,a&]:hover:bg-destructive/90",
				error:
					"bg-destructive/10 text-destructive-foreground dark:bg-destructive/16",
				info: "bg-info/10 text-info-foreground dark:bg-info/16",
				outline: "bg-muted text-foreground [button,a&]:hover:bg-muted/80",
				secondary:
					"bg-muted text-muted-foreground [button,a&]:hover:bg-muted/80",
				success: "bg-success/10 text-success-foreground dark:bg-success/16",
				warning: "bg-warning/10 text-warning-foreground dark:bg-warning/16",
			},
		},
	},
);

interface BadgeProps extends useRender.ComponentProps<"span"> {
	variant?: VariantProps<typeof badgeVariants>["variant"];
}

function Badge({ className, variant, render, ...props }: BadgeProps) {
	const defaultProps = {
		className: cn(badgeVariants({ className, variant })),
		"data-slot": "badge",
	};

	return useRender({
		defaultTagName: "span",
		props: mergeProps<"span">(defaultProps, props),
		render,
	});
}

export { Badge, badgeVariants };
