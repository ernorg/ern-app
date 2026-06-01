import type { ComponentProps, ReactNode } from "react";
import { cva, cx, type VariantProps } from "@/lib/utils";

const buttonVariants = cva({
	base: [
		"inline-flex items-center justify-center font-medium rounded-md",
		"cursor-pointer transition-all duration-300",
		"disabled:cursor-default disabled:opacity-60 disabled:pointer-events-none",
	],

	variants: {
		variant: {
			primary: "bg-white text-black hover:bg-white/90",
			secondary:
				"border border-white/20 bg-transparent text-white hover:bg-white/10",
			ghost: "bg-transparent text-white hover:bg-white/10",
			accent: "bg-primary text-white hover:bg-primary/90",
		},
		size: {
			sm: "px-2 py-1 text-xs gap-1",
			md: "px-3 py-2 text-sm gap-2",
			lg: "px-4 py-3 text-base gap-3",
		},
	},

	defaultVariants: {
		variant: "primary",
		size: "md",
	},
});

export type ButtonProps = Omit<ComponentProps<"button">, "size"> &
	VariantProps<typeof buttonVariants> & {
		children: ReactNode;
	};

export default function Button({
	children,
	className,
	variant,
	size,
	...props
}: ButtonProps) {
	return (
		<button
			className={cx(buttonVariants({ variant, size }), className)}
			{...props}
		>
			{children}
		</button>
	);
}

export { buttonVariants };
