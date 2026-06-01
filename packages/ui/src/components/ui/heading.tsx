import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const headingVariants = cva("font-display leading-none tracking-tight", {
	variants: {
		size: {
			sm: "text-lg leading-snug",
			base: "text-xl",
			md: "text-[22px] md:text-2xl tracking-[-0.01em]",
			lg: "text-3xl md:text-[44px] md:tracking-[-0.03em]",
			xl: "text-[34px] leading-[1.06] tracking-[-0.03em] md:text-[52px] md:tracking-[-2px]",
			"2xl":
				"text-[32px] leading-[1.06] tracking-[-0.03em] md:text-[64px] md:leading-[68px] md:tracking-[-2px]",
			"3xl":
				"text-[48px] leading-[1.02] tracking-[-0.04em] md:text-[80px] md:tracking-[-3px] lg:text-[80px]",
		},
		weight: {
			light: "font-light",
			regular: "font-normal",
			medium: "font-medium",
			semibold: "font-semibold",
		},
		tone: {
			default: "text-foreground",
			primary: "text-primary",
		},
	},
	defaultVariants: {
		size: "lg",
		weight: "regular",
		tone: "default",
	},
});

type HeadingTag = "h1" | "h2" | "h3" | "h4" | "h5" | "h6" | "p" | "span";

interface HeadingProps
	extends React.HTMLAttributes<HTMLHeadingElement>,
		VariantProps<typeof headingVariants> {
	as?: HeadingTag;
}

function Heading({
	as: Tag = "h2",
	size,
	weight,
	tone,
	className,
	...props
}: HeadingProps) {
	return (
		<Tag
			className={cn(headingVariants({ size, weight, tone, className }))}
			{...props}
		/>
	);
}

export { Heading, headingVariants, type HeadingProps };
