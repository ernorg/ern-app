"use client";

import { Toggle as TogglePrimitive } from "@base-ui/react/toggle";
import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const toggleVariants = cva(
	"relative inline-flex shrink-0 cursor-pointer select-none items-center justify-center gap-2 whitespace-nowrap border font-medium text-foreground outline-none transition-shadow focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-background disabled:pointer-events-none disabled:opacity-64 [&_svg:not([class*='opacity-'])]:opacity-80 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:-mx-0.5 [&_svg]:shrink-0",
	{
		defaultVariants: {
			size: "default",
			variant: "default",
		},
		variants: {
			size: {
				default:
					"h-9 min-w-9 px-[calc(--spacing(2)-1px)] text-base sm:h-8 sm:min-w-8 sm:text-sm",
				lg: "h-10 min-w-10 px-[calc(--spacing(2.5)-1px)] text-base sm:h-9 sm:min-w-9 sm:text-sm",
				sm: "h-8 min-w-8 px-[calc(--spacing(1.5)-1px)] text-base sm:h-7 sm:min-w-7 sm:text-sm",
				xs: "h-6 min-w-6 px-2.5 text-[11px] sm:h-5.5 sm:min-w-5.5 sm:px-2",
			},
			variant: {
				default:
					"rounded-full border-transparent pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:not-data-pressed:bg-accent data-pressed:bg-foreground/12",
				outline:
					"rounded-full pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:not-data-pressed:bg-accent border-input bg-background dark:bg-input/32 dark:data-pressed:bg-input dark:hover:bg-input/64",
				inline:
					"h-auto min-w-0 border-transparent rounded-none bg-transparent px-0 font-mono text-[10px] uppercase tracking-[0.12em] text-muted-foreground transition-colors hover:text-foreground/70 data-pressed:bg-transparent data-pressed:text-foreground",
			},
		},
	},
);

function Toggle({
	className,
	variant,
	size,
	...props
}: TogglePrimitive.Props & VariantProps<typeof toggleVariants>) {
	return (
		<TogglePrimitive
			className={cn(toggleVariants({ className, size, variant }))}
			data-slot="toggle"
			{...props}
		/>
	);
}

export { Toggle, toggleVariants };
