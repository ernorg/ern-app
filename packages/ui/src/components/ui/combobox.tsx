"use client";

import { Combobox as ComboboxPrimitive } from "@base-ui/react/combobox";
import { CaretUpDown, X } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import * as React from "react";
import { Input } from "./input";
import { ScrollArea } from "./scroll-area";

const ComboboxContext = React.createContext<{
	chipsRef: React.RefObject<Element | null> | null;
	multiple: boolean;
}>({
	chipsRef: null,
	multiple: false,
});

type ComboboxRootProps<
	ItemValue,
	Multiple extends boolean | undefined,
> = Parameters<typeof ComboboxPrimitive.Root<ItemValue, Multiple>>[0];

function Combobox<ItemValue, Multiple extends boolean | undefined = false>(
	props: ComboboxPrimitive.Root.Props<ItemValue, Multiple>,
) {
	const chipsRef = React.useRef<Element | null>(null);
	return (
		<ComboboxContext.Provider value={{ chipsRef, multiple: !!props.multiple }}>
			<ComboboxPrimitive.Root
				{...(props as ComboboxRootProps<ItemValue, Multiple>)}
			/>
		</ComboboxContext.Provider>
	);
}

function ComboboxInput({
	className,
	showTrigger = true,
	showClear = false,
	startAddon,
	...props
}: ComboboxPrimitive.Input.Props & {
	showTrigger?: boolean;
	showClear?: boolean;
	startAddon?: React.ReactNode;
	ref?: React.Ref<HTMLInputElement>;
}) {
	const { multiple } = React.useContext(ComboboxContext);

	// multiple mode
	if (multiple) {
		return (
			<ComboboxPrimitive.Input
				className={cn(
					"min-w-12 flex-1 ps-2 text-base outline-none sm:text-sm [[data-slot=combobox-chip]+&]:ps-0.5",
					className,
				)}
				data-slot="combobox-input"
				{...props}
			/>
		);
	}

	// single mode
	return (
		<div className="relative not-has-[>*.w-full]:w-fit w-full text-foreground has-disabled:opacity-64">
			{startAddon && (
				<div
					aria-hidden="true"
					className="pointer-events-none absolute inset-y-0 start-px z-10 flex items-center ps-3.5 opacity-80 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:-mx-0.5"
					data-slot="combobox-start-addon"
				>
					{startAddon}
				</div>
			)}
			<ComboboxPrimitive.Input
				className={cn(
					startAddon &&
						"*:data-[slot=combobox-input]:ps-[calc(--spacing(8.5)-1px)] sm:*:data-[slot=combobox-input]:ps-[calc(--spacing(8)-1px)]",
					"has-[+[data-slot=combobox-trigger],+[data-slot=combobox-clear]]:*:data-[slot=combobox-input]:pe-7",
					className,
				)}
				data-slot="combobox-input"
				render={<Input className="has-disabled:opacity-100" nativeInput />}
				{...props}
			/>
			{showTrigger && (
				<ComboboxTrigger className="absolute top-1/2 end-0.5 inline-flex size-8 shrink-0 -translate-y-1/2 cursor-pointer items-center justify-center rounded-md border border-transparent opacity-80 outline-none transition-opacity pointer-coarse:after:absolute pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:opacity-100 has-[+[data-slot=combobox-clear]]:hidden sm:size-7 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0">
					<CaretUpDown />
				</ComboboxTrigger>
			)}
			{showClear && (
				<ComboboxClear className="absolute top-1/2 end-0.5 inline-flex size-8 shrink-0 -translate-y-1/2 cursor-pointer items-center justify-center rounded-md border border-transparent opacity-80 outline-none transition-opacity pointer-coarse:after:absolute pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 hover:opacity-100 has-[+[data-slot=combobox-clear]]:hidden sm:size-7 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0">
					<X />
				</ComboboxClear>
			)}
		</div>
	);
}

function ComboboxTrigger({
	className,
	...props
}: ComboboxPrimitive.Trigger.Props) {
	return (
		<ComboboxPrimitive.Trigger
			className={className}
			data-slot="combobox-trigger"
			{...props}
		/>
	);
}

function ComboboxPopup({
	className,
	children,
	sideOffset = 4,
	...props
}: ComboboxPrimitive.Popup.Props & {
	sideOffset?: number;
}) {
	const { chipsRef } = React.useContext(ComboboxContext);

	return (
		<ComboboxPrimitive.Portal>
			<ComboboxPrimitive.Positioner
				anchor={chipsRef}
				className="z-50 select-none"
				data-slot="combobox-positioner"
				sideOffset={sideOffset}
			>
				<span
					className={cn(
						"relative flex max-h-full origin-(--transform-origin) rounded-lg bg-popover inset-ring-1 inset-ring-foreground/8 transition-[scale,opacity]",
						className,
					)}
				>
					<ComboboxPrimitive.Popup
						className="flex max-h-[min(var(--available-height),23rem)] w-(--anchor-width) max-w-(--available-width) flex-col text-foreground"
						data-slot="combobox-popup"
						{...props}
					>
						{children}
					</ComboboxPrimitive.Popup>
				</span>
			</ComboboxPrimitive.Positioner>
		</ComboboxPrimitive.Portal>
	);
}

function ComboboxItem({
	className,
	children,
	...props
}: ComboboxPrimitive.Item.Props) {
	return (
		<ComboboxPrimitive.Item
			className={cn(
				"flex min-h-8 in-data-[side=none]:min-w-[calc(var(--anchor-width)+1.25rem)] cursor-pointer items-center gap-2 rounded-md px-2 py-1 text-base outline-none data-disabled:pointer-events-none data-highlighted:bg-primary/8 data-selected:bg-primary/10 data-selected:text-primary data-disabled:opacity-64 sm:min-h-7 sm:text-sm [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0",
				className,
			)}
			data-slot="combobox-item"
			{...props}
		>
			{children}
		</ComboboxPrimitive.Item>
	);
}

function ComboboxSeparator({
	className,
	...props
}: ComboboxPrimitive.Separator.Props) {
	return (
		<ComboboxPrimitive.Separator
			className={cn("mx-2 my-1 h-px bg-border last:hidden", className)}
			data-slot="combobox-separator"
			{...props}
		/>
	);
}

function ComboboxGroup({
	className,
	heading,
	children,
	...props
}: ComboboxPrimitive.Group.Props & { heading?: string }) {
	return (
		<ComboboxPrimitive.Group
			className={cn("[[role=group]+&]:mt-1.5", className)}
			data-slot="combobox-group"
			{...props}
		>
			{heading && <ComboboxGroupLabel>{heading}</ComboboxGroupLabel>}
			{children}
		</ComboboxPrimitive.Group>
	);
}

function ComboboxGroupLabel({
	className,
	...props
}: ComboboxPrimitive.GroupLabel.Props) {
	return (
		<ComboboxPrimitive.GroupLabel
			className={cn(
				"px-2 py-1.5 font-medium text-muted-foreground text-xs",
				className,
			)}
			data-slot="combobox-group-label"
			{...props}
		/>
	);
}

function ComboboxEmpty({ className, ...props }: ComboboxPrimitive.Empty.Props) {
	return (
		<ComboboxPrimitive.Empty
			className={cn(
				"not-empty:p-2 text-center text-base text-muted-foreground sm:text-sm",
				className,
			)}
			data-slot="combobox-empty"
			{...props}
		/>
	);
}

function ComboboxRow({ className, ...props }: ComboboxPrimitive.Row.Props) {
	return (
		<ComboboxPrimitive.Row
			className={className}
			data-slot="combobox-row"
			{...props}
		/>
	);
}

function ComboboxValue({ ...props }: ComboboxPrimitive.Value.Props) {
	return <ComboboxPrimitive.Value data-slot="combobox-value" {...props} />;
}

function ComboboxList({ className, ...props }: ComboboxPrimitive.List.Props) {
	return (
		<ScrollArea scrollbarGutter scrollFade>
			<ComboboxPrimitive.List
				className={cn(
					"not-empty:scroll-py-1 not-empty:px-1 not-empty:py-1 in-data-has-overflow-y:pe-3",
					className,
				)}
				data-slot="combobox-list"
				{...props}
			/>
		</ScrollArea>
	);
}

function ComboboxClear({ className, ...props }: ComboboxPrimitive.Clear.Props) {
	return (
		<ComboboxPrimitive.Clear
			className={className}
			data-slot="combobox-clear"
			{...props}
		/>
	);
}

function ComboboxStatus({
	className,
	...props
}: ComboboxPrimitive.Status.Props) {
	return (
		<ComboboxPrimitive.Status
			className={cn(
				"px-3 py-2 font-medium text-muted-foreground text-xs empty:m-0 empty:p-0",
				className,
			)}
			data-slot="combobox-status"
			{...props}
		/>
	);
}

function ComboboxCollection(props: ComboboxPrimitive.Collection.Props) {
	return (
		<ComboboxPrimitive.Collection data-slot="combobox-collection" {...props} />
	);
}

function ComboboxChips({
	className,
	children,
	startAddon,
	...props
}: ComboboxPrimitive.Chips.Props & {
	startAddon?: React.ReactNode;
}) {
	const { chipsRef } = React.useContext(ComboboxContext);

	return (
		<ComboboxPrimitive.Chips
			className={cn(
				"relative inline-flex min-h-11 w-full flex-wrap gap-1.5 rounded-lg bg-foreground/5 inset-ring-1 inset-ring-foreground/8 p-1.5 text-base outline-none transition-shadow *:min-h-7 focus-within:ring-2 focus-within:ring-primary/24 has-disabled:pointer-events-none has-aria-invalid:inset-ring-destructive/36 has-disabled:opacity-64 focus-within:has-aria-invalid:ring-2 focus-within:has-aria-invalid:ring-destructive/48 sm:min-h-10 sm:text-sm sm:*:min-h-6",
				className,
			)}
			data-slot="combobox-chips"
			onMouseDown={(e) => {
				const target = e.target as HTMLElement;
				const isChip = target.closest('[data-slot="combobox-chip"]');
				if (isChip || !chipsRef?.current) {
					return;
				}
				e.preventDefault();
				const input: HTMLInputElement | null =
					chipsRef.current.querySelector("input");
				if (input && !chipsRef.current.querySelector("input:focus")) {
					input.focus();
				}
			}}
			ref={chipsRef as React.Ref<HTMLDivElement> | null}
			{...props}
		>
			{startAddon && (
				<div
					aria-hidden="true"
					className="flex shrink-0 items-center ps-2 opacity-80 has-[+[data-slot=combobox-chip]]:pe-2 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:-ms-0.5 [&_svg]:-me-1.5"
					data-slot="combobox-start-addon"
				>
					{startAddon}
				</div>
			)}
			{children}
		</ComboboxPrimitive.Chips>
	);
}

function ComboboxChip({ children, ...props }: ComboboxPrimitive.Chip.Props) {
	return (
		<ComboboxPrimitive.Chip
			className="flex items-center rounded-[calc(var(--radius-md)-1px)] bg-accent ps-2 font-medium text-accent-foreground text-sm outline-none sm:text-xs/(--text-xs--line-height) [&_svg:not([class*='size-'])]:size-4 sm:[&_svg:not([class*='size-'])]:size-3.5"
			data-slot="combobox-chip"
			{...props}
		>
			{children}
			<ComboboxChipRemove />
		</ComboboxPrimitive.Chip>
	);
}

function ComboboxChipRemove(props: ComboboxPrimitive.ChipRemove.Props) {
	return (
		<ComboboxPrimitive.ChipRemove
			aria-label="Remove"
			className="h-full shrink-0 cursor-pointer px-1.5 opacity-80 hover:opacity-100 [&_svg:not([class*='size-'])]:size-4 sm:[&_svg:not([class*='size-'])]:size-3.5"
			data-slot="combobox-chip-remove"
			{...props}
		>
			<X />
		</ComboboxPrimitive.ChipRemove>
	);
}

const useComboboxFilter = ComboboxPrimitive.useFilter;

export {
	Combobox,
	ComboboxInput,
	ComboboxTrigger,
	ComboboxPopup,
	ComboboxPopup as ComboboxContent,
	ComboboxItem,
	ComboboxSeparator,
	ComboboxGroup,
	ComboboxGroupLabel,
	ComboboxEmpty,
	ComboboxValue,
	ComboboxList,
	ComboboxClear,
	ComboboxStatus,
	ComboboxRow,
	ComboboxCollection,
	ComboboxChips,
	ComboboxChip,
	useComboboxFilter,
};
