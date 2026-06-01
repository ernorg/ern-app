"use client";

import { Fieldset as FieldsetPrimitive } from "@base-ui/react/fieldset";

import { cn } from "@ui/lib/utils";

function Fieldset({ className, ...props }: FieldsetPrimitive.Root.Props) {
	return (
		<FieldsetPrimitive.Root
			className={cn("flex w-full flex-col gap-6", className)}
			data-slot="fieldset"
			{...props}
		/>
	);
}
function FieldsetLegend({
	className,
	...props
}: FieldsetPrimitive.Legend.Props) {
	return (
		<FieldsetPrimitive.Legend
			className={cn(
				"font-medium text-base text-foreground sm:text-sm",
				className,
			)}
			data-slot="fieldset-legend"
			{...props}
		/>
	);
}

export { Fieldset, FieldsetLegend };
