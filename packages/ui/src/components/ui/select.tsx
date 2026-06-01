"use client";

import { Select as SelectPrimitive } from "@base-ui/react/select";
import { CaretDown, CaretUp, CaretUpDown } from "@phosphor-icons/react";

import { cn } from "@ui/lib/utils";

const Select = SelectPrimitive.Root;

function SelectTrigger({
	className,
	children,
	...props
}: SelectPrimitive.Trigger.Props) {
	return (
		<SelectPrimitive.Trigger
			className={cn(
				"relative inline-flex h-11 w-full min-w-36 select-none items-center justify-center gap-2 rounded-lg bg-foreground/5 inset-ring-1 inset-ring-foreground/8 px-3.5 text-left text-base text-foreground outline-none transition-shadow pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 focus-visible:ring-2 focus-visible:ring-primary/24 aria-invalid:inset-ring-destructive/36 focus-visible:aria-invalid:ring-2 focus-visible:aria-invalid:ring-destructive/48 data-disabled:pointer-events-none data-disabled:opacity-64 sm:h-10 sm:text-sm [&_svg:not([class*='opacity-'])]:opacity-80 [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0",
				className,
			)}
			data-slot="select-trigger"
			{...props}
		>
			{children}
			<SelectPrimitive.Icon data-slot="select-icon">
				<CaretUpDown className="-me-1 size-4.5 opacity-80 sm:size-4" />
			</SelectPrimitive.Icon>
		</SelectPrimitive.Trigger>
	);
}

function SelectValue({ className, ...props }: SelectPrimitive.Value.Props) {
	return (
		<SelectPrimitive.Value
			className={cn(
				"flex-1 truncate data-placeholder:text-muted-foreground",
				className,
			)}
			data-slot="select-value"
			{...props}
		/>
	);
}

function SelectPopup({
	className,
	children,
	sideOffset = 4,
	alignItemWithTrigger = true,
	...props
}: SelectPrimitive.Popup.Props & {
	sideOffset?: SelectPrimitive.Positioner.Props["sideOffset"];
	alignItemWithTrigger?: SelectPrimitive.Positioner.Props["alignItemWithTrigger"];
}) {
	return (
		<SelectPrimitive.Portal>
			<SelectPrimitive.Positioner
				alignItemWithTrigger={alignItemWithTrigger}
				className="z-50 select-none"
				data-slot="select-positioner"
				sideOffset={sideOffset}
			>
				<SelectPrimitive.Popup
					className="origin-(--transform-origin) text-foreground"
					data-slot="select-popup"
					{...props}
				>
					<SelectPrimitive.ScrollUpArrow
						className="top-0 z-50 flex h-6 w-full cursor-default items-center justify-center before:pointer-events-none before:absolute before:inset-x-px before:top-px before:h-[200%] before:rounded-t-[calc(var(--radius-lg)-1px)] before:bg-linear-to-b before:from-50% before:from-popover"
						data-slot="select-scroll-up-arrow"
					>
						<CaretUp className="relative size-4.5 sm:size-4" />
					</SelectPrimitive.ScrollUpArrow>
					<div className="relative h-full rounded-lg bg-popover inset-ring-1 inset-ring-foreground/8">
						<SelectPrimitive.List
							className={cn(
								"max-h-(--available-height) min-w-(--anchor-width) overflow-y-auto p-1",
								className,
							)}
							data-slot="select-list"
						>
							{children}
						</SelectPrimitive.List>
					</div>
					<SelectPrimitive.ScrollDownArrow
						className="bottom-0 z-50 flex h-6 w-full cursor-default items-center justify-center before:pointer-events-none before:absolute before:inset-x-px before:bottom-px before:h-[200%] before:rounded-b-[calc(var(--radius-lg)-1px)] before:bg-linear-to-t before:from-50% before:from-popover"
						data-slot="select-scroll-down-arrow"
					>
						<CaretDown className="relative size-4.5 sm:size-4" />
					</SelectPrimitive.ScrollDownArrow>
				</SelectPrimitive.Popup>
			</SelectPrimitive.Positioner>
		</SelectPrimitive.Portal>
	);
}

function SelectItem({
	className,
	children,
	...props
}: SelectPrimitive.Item.Props) {
	return (
		<SelectPrimitive.Item
			className={cn(
				"flex min-h-8 in-data-[side=none]:min-w-[calc(var(--anchor-width)+1.25rem)] cursor-pointer items-center gap-2 rounded-md px-2 py-1 text-base outline-none data-disabled:pointer-events-none data-highlighted:bg-primary/8 data-selected:bg-primary/10 data-selected:text-primary data-disabled:opacity-64 sm:min-h-7 sm:text-sm [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4 [&_svg]:pointer-events-none [&_svg]:shrink-0",
				className,
			)}
			data-slot="select-item"
			{...props}
		>
			<SelectPrimitive.ItemText className="min-w-0">
				{children}
			</SelectPrimitive.ItemText>
		</SelectPrimitive.Item>
	);
}

function SelectSeparator({
	className,
	...props
}: SelectPrimitive.Separator.Props) {
	return (
		<SelectPrimitive.Separator
			className={cn("mx-2 my-1 h-px bg-border", className)}
			data-slot="select-separator"
			{...props}
		/>
	);
}

function SelectGroup(props: SelectPrimitive.Group.Props) {
	return <SelectPrimitive.Group data-slot="select-group" {...props} />;
}

function SelectGroupLabel(props: SelectPrimitive.GroupLabel.Props) {
	return (
		<SelectPrimitive.GroupLabel
			className="px-2 py-1.5 font-medium text-muted-foreground text-xs"
			data-slot="select-group-label"
			{...props}
		/>
	);
}

export {
	Select,
	SelectTrigger,
	SelectValue,
	SelectPopup,
	SelectPopup as SelectContent,
	SelectItem,
	SelectSeparator,
	SelectGroup,
	SelectGroupLabel,
};
