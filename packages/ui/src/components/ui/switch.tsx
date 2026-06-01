"use client";

import { Switch as SwitchPrimitive } from "@base-ui/react/switch";
import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const switchVariants = cva(
	"inline-flex h-[calc(var(--thumb-size)+2px)] w-[calc(var(--thumb-size)*2-2px)] shrink-0 items-center rounded-full p-px outline-none transition-[background-color,box-shadow] duration-200 focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-background data-checked:bg-primary data-unchecked:bg-input data-disabled:opacity-64",
	{
		variants: {
			size: {
				default: "[--thumb-size:--spacing(6)] sm:[--thumb-size:--spacing(5)]",
				sm: "[--thumb-size:--spacing(5)] sm:[--thumb-size:--spacing(4)]",
				lg: "[--thumb-size:--spacing(7)] sm:[--thumb-size:--spacing(6)]",
			},
		},
		defaultVariants: {
			size: "default",
		},
	},
);

interface SwitchProps
	extends SwitchPrimitive.Root.Props,
		VariantProps<typeof switchVariants> {}

function Switch({ className, size, ...props }: SwitchProps) {
	return (
		<SwitchPrimitive.Root
			className={cn(switchVariants({ size }), className)}
			data-slot="switch"
			{...props}
		>
			<SwitchPrimitive.Thumb
				className={cn(
					"pointer-events-none block aspect-square h-full origin-left in-[[role=switch]:active,[data-slot=label]:active]:not-data-disabled:scale-x-110 in-[[role=switch]:active,[data-slot=label]:active]:rounded-[var(--thumb-size)/calc(var(--thumb-size)*1.1)] rounded-(--thumb-size) bg-background will-change-transform [transition:translate_.15s,border-radius_.15s,scale_.1s_.1s,transform-origin_.15s] data-checked:origin-[var(--thumb-size)_50%] data-checked:translate-x-[calc(var(--thumb-size)-4px)]",
				)}
				data-slot="switch-thumb"
			/>
		</SwitchPrimitive.Root>
	);
}

export { Switch, switchVariants };
