"use client";

import { Input as InputPrimitive } from "@base-ui/react/input";
import { cn } from "@ui/lib/utils";
import type * as React from "react";

type InputProps = Omit<
	InputPrimitive.Props & React.RefAttributes<HTMLInputElement>,
	"size"
> & {
	size?: number;
	variant?: "default" | "amount" | "ghost";
	unstyled?: boolean;
	nativeInput?: boolean;
};

function Input({
	className,
	size,
	variant = "default",
	unstyled = false,
	nativeInput = false,
	...props
}: InputProps) {
	const isPlain = variant === "amount" || variant === "ghost";

	const inputClassName = cn(
		"w-full min-w-0 outline-none",
		!isPlain &&
			"h-11 rounded-[inherit] px-3.5 leading-11 placeholder:text-muted-foreground/60 sm:h-10 sm:leading-10",
		// Amount variant — large numeric display for deposit/withdraw flows
		variant === "amount" &&
			"min-w-[1ch] p-0 text-center text-[3.75rem] leading-none font-semibold placeholder:text-muted-foreground/50",
		// Ghost variant — borderless inline input
		variant === "ghost" &&
			"px-0 text-lg leading-normal placeholder:text-muted-foreground/50 placeholder:text-sm sm:text-lg",
		props.type === "search" &&
			"[&::-webkit-search-cancel-button]:appearance-none [&::-webkit-search-decoration]:appearance-none [&::-webkit-search-results-button]:appearance-none [&::-webkit-search-results-decoration]:appearance-none",
		props.type === "file" &&
			"text-muted-foreground file:me-3 file:bg-transparent file:font-medium file:text-foreground file:text-sm",
	);

	return (
		<span
			className={
				cn(
					!unstyled &&
						!isPlain &&
						"relative inline-flex w-full rounded-lg bg-foreground/5 text-base text-foreground inset-ring-1 inset-ring-foreground/8 transition-shadow has-focus-visible:ring-2 has-focus-visible:ring-primary/24 has-aria-invalid:inset-ring-destructive/36 has-focus-visible:has-aria-invalid:ring-2 has-focus-visible:has-aria-invalid:ring-destructive/48 has-disabled:opacity-64 sm:text-sm",
					!unstyled &&
						isPlain &&
						"relative inline-flex w-full rounded-lg transition-shadow has-focus-visible:ring-2 has-focus-visible:ring-primary/24 has-aria-invalid:inset-ring-destructive/36 has-focus-visible:has-aria-invalid:ring-2 has-focus-visible:has-aria-invalid:ring-destructive/48 has-disabled:opacity-64",
					className,
				) || undefined
			}
			data-slot="input-control"
		>
			{nativeInput ? (
				<input
					className={inputClassName}
					data-slot="input"
					size={size}
					{...props}
				/>
			) : (
				<InputPrimitive
					className={inputClassName}
					data-slot="input"
					size={size}
					{...props}
				/>
			)}
		</span>
	);
}

export { Input, type InputProps };
