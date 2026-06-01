"use client";

import { Avatar as AvatarPrimitive } from "@base-ui/react/avatar";
import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";
import * as React from "react";

const avatarVariants = cva(
	"inline-flex shrink-0 select-none items-center justify-center overflow-hidden rounded-full bg-background align-middle font-medium",
	{
		variants: {
			size: {
				xs: "size-6 text-[10px]",
				sm: "size-8 text-xs",
				default: "size-10 text-sm",
				lg: "size-12 text-base",
				xl: "size-14 text-lg",
			},
		},
		defaultVariants: {
			size: "default",
		},
	},
);

interface AvatarProps
	extends AvatarPrimitive.Root.Props,
		VariantProps<typeof avatarVariants> {}

function Avatar({ className, size, ...props }: AvatarProps) {
	return (
		<AvatarPrimitive.Root
			className={cn(avatarVariants({ size }), className)}
			data-slot="avatar"
			{...props}
		/>
	);
}

function AvatarImage({ className, ...props }: AvatarPrimitive.Image.Props) {
	return (
		<AvatarPrimitive.Image
			className={cn("size-full object-cover", className)}
			data-slot="avatar-image"
			{...props}
		/>
	);
}

function AvatarFallback({
	className,
	...props
}: AvatarPrimitive.Fallback.Props) {
	return (
		<AvatarPrimitive.Fallback
			className={cn(
				"flex size-full items-center justify-center rounded-full bg-muted",
				className,
			)}
			data-slot="avatar-fallback"
			{...props}
		/>
	);
}

function AvatarGroup({
	className,
	children,
	max = 4,
	...props
}: React.ComponentProps<"div"> & { max?: number }) {
	const childArray = React.Children.toArray(children);
	const visibleChildren = childArray.slice(0, max);
	const remainingCount = childArray.length - max;

	return (
		<div
			className={cn("flex -space-x-2", className)}
			data-slot="avatar-group"
			{...props}
		>
			{visibleChildren}
			{remainingCount > 0 && (
				<Avatar className="border-2 border-background">
					<AvatarFallback>+{remainingCount}</AvatarFallback>
				</Avatar>
			)}
		</div>
	);
}

export { Avatar, AvatarImage, AvatarFallback, AvatarGroup, avatarVariants };
