"use client";

import { Field as FieldPrimitive } from "@base-ui/react/field";
import { mergeProps } from "@base-ui/react/merge-props";
import { cn } from "@ui/lib/utils";
import type * as React from "react";

type TextareaProps = Omit<React.ComponentProps<"textarea">, "size"> & {
	unstyled?: boolean;
};

function Textarea({ className, unstyled = false, ...props }: TextareaProps) {
	return (
		<span
			className={
				cn(
					!unstyled &&
						"relative inline-flex w-full rounded-lg bg-foreground/5 text-base text-foreground inset-ring-1 inset-ring-foreground/8 transition-shadow has-focus-visible:ring-2 has-focus-visible:ring-primary/24 has-aria-invalid:inset-ring-destructive/36 has-focus-visible:has-aria-invalid:ring-2 has-focus-visible:has-aria-invalid:ring-destructive/48 has-disabled:opacity-64 sm:text-sm",
					className,
				) || undefined
			}
			data-slot="textarea-control"
		>
			<FieldPrimitive.Control
				render={(defaultProps) => (
					<textarea
						className="field-sizing-content min-h-24 w-full rounded-[inherit] px-3.5 py-2.5 outline-none placeholder:text-muted-foreground/60 max-sm:min-h-28"
						data-slot="textarea"
						{...mergeProps(defaultProps, props)}
					/>
				)}
			/>
		</span>
	);
}

export { Textarea, type TextareaProps };
