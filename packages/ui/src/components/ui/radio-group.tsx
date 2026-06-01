"use client";

import { Radio as RadioPrimitive } from "@base-ui/react/radio";
import { RadioGroup as RadioGroupPrimitive } from "@base-ui/react/radio-group";

import { cn } from "@ui/lib/utils";

function RadioGroup({ className, ...props }: RadioGroupPrimitive.Props) {
	return (
		<RadioGroupPrimitive
			className={cn("flex flex-col gap-3", className)}
			data-slot="radio-group"
			{...props}
		/>
	);
}

function Radio({ className, ...props }: RadioPrimitive.Root.Props) {
	return (
		<RadioPrimitive.Root
			className={cn(
				"relative inline-flex size-5 shrink-0 items-center justify-center rounded-full bg-foreground/6 outline-none inset-ring-1 inset-ring-foreground/12 transition-shadow focus-visible:ring-2 focus-visible:ring-primary/24 aria-invalid:inset-ring-destructive/36 focus-visible:aria-invalid:ring-2 focus-visible:aria-invalid:ring-destructive/48 data-disabled:opacity-64 sm:size-4.5",
				className,
			)}
			data-slot="radio"
			{...props}
		>
			<RadioPrimitive.Indicator
				className="absolute inset-0 flex size-5 items-center justify-center rounded-full before:size-2 before:rounded-full before:bg-primary-foreground data-unchecked:hidden data-checked:bg-primary sm:size-4.5 sm:before:size-2"
				data-slot="radio-indicator"
			/>
		</RadioPrimitive.Root>
	);
}

export { RadioGroup, Radio, Radio as RadioGroupItem };
