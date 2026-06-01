"use client";

import { NumberField as NumberFieldPrimitive } from "@base-ui/react/number-field";
import { Minus, Plus } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import * as React from "react";
import { Label } from "./label";

const NumberFieldContext = React.createContext<{
	fieldId: string;
} | null>(null);

function NumberField({
	id,
	className,
	...props
}: NumberFieldPrimitive.Root.Props) {
	const generatedId = React.useId();
	const fieldId = id ?? generatedId;

	return (
		<NumberFieldContext.Provider value={{ fieldId }}>
			<NumberFieldPrimitive.Root
				className={cn("flex w-full flex-col items-start gap-2", className)}
				data-slot="number-field"
				id={fieldId}
				{...props}
			/>
		</NumberFieldContext.Provider>
	);
}

function NumberFieldGroup({
	className,
	...props
}: NumberFieldPrimitive.Group.Props) {
	return (
		<NumberFieldPrimitive.Group
			className={cn(
				"relative flex w-full justify-between rounded-lg bg-foreground/5 text-base text-foreground inset-ring-1 inset-ring-foreground/8 transition-shadow focus-within:ring-2 focus-within:ring-primary/24 has-aria-invalid:inset-ring-destructive/36 focus-within:has-aria-invalid:ring-2 focus-within:has-aria-invalid:ring-destructive/48 data-disabled:pointer-events-none data-disabled:opacity-64 sm:text-sm [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0",
				className,
			)}
			data-slot="number-field-group"
			{...props}
		/>
	);
}

function NumberFieldDecrement({
	className,
	...props
}: NumberFieldPrimitive.Decrement.Props) {
	return (
		<NumberFieldPrimitive.Decrement
			className={cn(
				"relative flex shrink-0 cursor-pointer items-center justify-center rounded-s-(--radius-lg) px-3.5 transition-colors pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:bg-foreground/5",
				className,
			)}
			data-slot="number-field-decrement"
			{...props}
		>
			<Minus />
		</NumberFieldPrimitive.Decrement>
	);
}

function NumberFieldIncrement({
	className,
	...props
}: NumberFieldPrimitive.Increment.Props) {
	return (
		<NumberFieldPrimitive.Increment
			className={cn(
				"relative flex shrink-0 cursor-pointer items-center justify-center rounded-e-(--radius-lg) px-3.5 transition-colors pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:bg-foreground/5",
				className,
			)}
			data-slot="number-field-increment"
			{...props}
		>
			<Plus />
		</NumberFieldPrimitive.Increment>
	);
}

function NumberFieldInput({
	className,
	...props
}: NumberFieldPrimitive.Input.Props) {
	return (
		<NumberFieldPrimitive.Input
			className={cn(
				"h-11 w-full min-w-0 grow bg-transparent px-3.5 text-center tabular-nums leading-11 outline-none sm:h-10 sm:leading-10",
				className,
			)}
			data-slot="number-field-input"
			{...props}
		/>
	);
}

function NumberFieldScrubArea({
	className,
	label,
	...props
}: NumberFieldPrimitive.ScrubArea.Props & {
	label: string;
}) {
	const context = React.useContext(NumberFieldContext);

	if (!context) {
		throw new Error(
			"NumberFieldScrubArea must be used within a NumberField component for accessibility.",
		);
	}

	return (
		<NumberFieldPrimitive.ScrubArea
			className={cn("flex cursor-ew-resize", className)}
			data-slot="number-field-scrub-area"
			{...props}
		>
			<Label className="cursor-ew-resize" htmlFor={context.fieldId}>
				{label}
			</Label>
			<NumberFieldPrimitive.ScrubAreaCursor className="drop-shadow-[0_1px_1px_#0008] filter">
				<CursorGrowIcon />
			</NumberFieldPrimitive.ScrubAreaCursor>
		</NumberFieldPrimitive.ScrubArea>
	);
}

function CursorGrowIcon(props: React.ComponentProps<"svg">) {
	return (
		<svg
			aria-hidden="true"
			fill="black"
			focusable="false"
			height="14"
			stroke="white"
			viewBox="0 0 24 14"
			width="26"
			xmlns="http://www.w3.org/2000/svg"
			{...props}
		>
			<path d="M19.5 5.5L6.49737 5.51844V2L1 6.9999L6.5 12L6.49737 8.5L19.5 8.5V12L25 6.9999L19.5 2V5.5Z" />
		</svg>
	);
}

export {
	NumberField,
	NumberFieldScrubArea,
	NumberFieldDecrement,
	NumberFieldIncrement,
	NumberFieldGroup,
	NumberFieldInput,
};
