import type { ReactNode } from "react";

interface DefaultLinkProps {
	href: string;
	children?: ReactNode;
	className?: string;
	target?: string;
	rel?: string;
	onClick?: React.MouseEventHandler;
}

function DefaultLink({
	href,
	children,
	className,
	target,
	rel,
	onClick,
}: DefaultLinkProps) {
	return (
		<a
			className={className}
			href={href}
			onClick={onClick}
			rel={rel}
			target={target}
		>
			{children}
		</a>
	);
}

export { DefaultLink, type DefaultLinkProps };
