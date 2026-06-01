"use client";

import { Tabs as TabsPrimitive } from "@base-ui/react/tabs";

import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const tabsListVariants = cva(
	"relative z-0 flex w-fit items-center justify-center text-muted-foreground data-[orientation=vertical]:flex-col",
	{
		defaultVariants: {
			variant: "default",
		},
		variants: {
			variant: {
				default:
					"rounded-lg bg-foreground/7 text-foreground *:data-[slot=tabs-tab]:data-active:text-background",
				underline:
					"data-[orientation=vertical]:px-1 data-[orientation=horizontal]:py-1 *:data-[slot=tabs-tab]:hover:bg-accent *:data-[slot=tabs-tab]:data-active:text-foreground",
			},
		},
	},
);

const tabsIndicatorVariants = cva(
	"absolute transition-all duration-200 ease-in-out",
	{
		defaultVariants: {
			variant: "default",
		},
		variants: {
			variant: {
				default: "-z-1 rounded-md bg-foreground",
				underline: "z-10 bg-primary",
			},
		},
	},
);

const tabsTabVariants = cva(
	"relative flex shrink-0 grow cursor-pointer items-center justify-center gap-1.5 whitespace-nowrap rounded-lg border border-transparent px-[calc(--spacing(2)-1px)] font-medium outline-none transition-[color,background-color,box-shadow] hover:not-data-active:bg-foreground/10 focus-visible:ring-2 focus-visible:ring-ring data-disabled:pointer-events-none data-[orientation=vertical]:w-full data-[orientation=vertical]:justify-start data-disabled:opacity-64 [&_svg]:pointer-events-none [&_svg]:-mx-0.5 [&_svg]:shrink-0",
	{
		defaultVariants: {
			size: "default",
		},
		variants: {
			size: {
				sm: "h-7 min-w-7 text-xs px-[calc(--spacing(1.5)-1px)] [&_svg:not([class*='size-'])]:size-3.5",
				default:
					"h-9 text-base sm:h-8 sm:min-w-8 sm:text-sm [&_svg:not([class*='size-'])]:size-4.5 sm:[&_svg:not([class*='size-'])]:size-4",
			},
		},
	},
);

type TabsVariant = VariantProps<typeof tabsListVariants>["variant"];

function Tabs({ className, ...props }: TabsPrimitive.Root.Props) {
	return (
		<TabsPrimitive.Root
			className={cn(
				"flex flex-col gap-2 data-[orientation=vertical]:flex-row",
				className,
			)}
			data-slot="tabs"
			{...props}
		/>
	);
}

function TabsList({
	variant,
	className,
	children,
	...props
}: TabsPrimitive.List.Props & {
	variant?: TabsVariant;
}) {
	return (
		<TabsPrimitive.List
			className={cn(tabsListVariants({ variant, className }))}
			data-slot="tabs-list"
			{...props}
		>
			{children}
			<TabsPrimitive.Indicator
				className={cn(tabsIndicatorVariants({ variant }))}
				data-slot="tab-indicator"
				style={
					variant === "underline"
						? {
								left: 0,
								bottom: 0,
								width: "var(--active-tab-width)",
								height: 2,
								transform: "translateX(var(--active-tab-left))",
							}
						: {
								left: 0,
								top: 0,
								width: "var(--active-tab-width)",
								height: "var(--active-tab-height)",
								transform:
									"translate(var(--active-tab-left), var(--active-tab-top))",
							}
				}
			/>
		</TabsPrimitive.List>
	);
}

function TabsTab({
	className,
	size,
	...props
}: TabsPrimitive.Tab.Props & {
	size?: VariantProps<typeof tabsTabVariants>["size"];
}) {
	return (
		<TabsPrimitive.Tab
			className={cn(tabsTabVariants({ size, className }))}
			data-slot="tabs-tab"
			{...props}
		/>
	);
}

function TabsPanel({ className, ...props }: TabsPrimitive.Panel.Props) {
	return (
		<TabsPrimitive.Panel
			className={cn("flex-1 outline-none", className)}
			data-slot="tabs-content"
			{...props}
		/>
	);
}

export {
	Tabs,
	TabsList,
	tabsListVariants,
	TabsTab,
	TabsTab as TabsTrigger,
	tabsTabVariants,
	tabsIndicatorVariants,
	TabsPanel,
	TabsPanel as TabsContent,
};
