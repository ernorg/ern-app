import {
	CheckCircle,
	CircleNotch,
	Info,
	Warning,
	XCircle,
} from "@phosphor-icons/react";
import { Toaster as SonnerPrimitive, type ToasterProps, toast } from "sonner";

const Sonner = ({ theme = "light", ...props }: ToasterProps) => {
	return (
		<SonnerPrimitive
			className="toaster group"
			icons={{
				success: <CheckCircle className="size-4" />,
				info: <Info className="size-4" />,
				warning: <Warning className="size-4" />,
				error: <XCircle className="size-4" />,
				loading: <CircleNotch className="size-4 animate-spin" />,
			}}
			style={
				{
					"--normal-bg": "var(--popover)",
					"--normal-text": "var(--popover-foreground)",
					"--normal-border": "var(--border)",
					"--border-radius": "var(--radius)",
				} as React.CSSProperties
			}
			theme={theme as ToasterProps["theme"]}
			toastOptions={{
				classNames: {
					toast: "cn-toast",
				},
			}}
			{...props}
		/>
	);
};

export { Sonner, toast };
