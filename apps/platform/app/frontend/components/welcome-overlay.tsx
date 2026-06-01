import { X } from "@phosphor-icons/react";
import * as Dialog from "@radix-ui/react-dialog";
import { useEffect, useRef, useState } from "react";

import { Button } from "ui";
import type { WelcomeOverlayTranslations } from "@/lib/types";

const COOKIE_NAME = "ern_terms_accepted";

function getCookie(name: string): string | undefined {
	const value = `; ${document.cookie}`;
	const parts = value.split(`; ${name}=`);
	if (parts.length === 2) return parts.pop()?.split(";").shift();
}

function setCookie(name: string, value: string, days: number) {
	const expires = new Date(Date.now() + days * 864e5).toUTCString();
	const secure = window.isSecureContext ? "; Secure" : "";
	// biome-ignore lint/suspicious/noDocumentCookie: no Cookie Store API support needed
	document.cookie = `${name}=${value}; expires=${expires}; path=/; SameSite=Lax${secure}`;
}

interface WelcomeOverlayProps {
	translations: WelcomeOverlayTranslations;
}

export function WelcomeOverlay({ translations }: WelcomeOverlayProps) {
	const [show, setShow] = useState(false);
	const acceptedRef = useRef(false);

	useEffect(() => {
		if (!getCookie(COOKIE_NAME)) {
			setShow(true);
		}
	}, []);

	function handleLaunchApp() {
		setCookie(COOKIE_NAME, "1", 365);
		acceptedRef.current = true;
		setShow(false);
	}

	function handleClose() {
		window.location.href = "https://ern.app";
	}

	return (
		<Dialog.Root
			open={show}
			onOpenChange={(open) => {
				if (!open && !acceptedRef.current) handleClose();
			}}
		>
			<Dialog.Portal>
				<Dialog.Overlay className="fixed inset-0 z-50 bg-foreground/60 backdrop-blur-sm" />
				<Dialog.Content
					className="fixed left-1/2 top-1/2 z-50 w-[calc(100%-2rem)] max-w-md -translate-x-1/2 -translate-y-1/2 rounded-xl bg-card p-8 shadow-2xl"
					onEscapeKeyDown={handleClose}
					onPointerDownOutside={(e) => e.preventDefault()}
				>
					<Dialog.Close asChild>
						<button
							type="button"
							onClick={handleClose}
							className="absolute right-4 top-4 cursor-pointer text-muted-foreground transition-colors hover:text-foreground focus:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2"
							aria-label="Close"
						>
							<X className="size-5" />
						</button>
					</Dialog.Close>

					<div className="flex flex-col items-center space-y-6 text-center">
						<Dialog.Title className="text-2xl font-bold text-foreground">
							{translations.title}
						</Dialog.Title>

						<Dialog.Description className="text-sm text-muted-foreground">
							{translations.description}{" "}
							<a
								href="https://ern.app/terms"
								target="_blank"
								rel="noopener noreferrer"
								className="font-medium text-primary hover:underline"
							>
								{translations.terms}
							</a>{" "}
							{translations.conjunction}{" "}
							<a
								href="https://ern.app/privacy-policy"
								target="_blank"
								rel="noopener noreferrer"
								className="font-medium text-primary hover:underline"
							>
								{translations.privacy}
							</a>
						</Dialog.Description>

						<Button
							variant="solid"
							colorScheme="primary"
							onClick={handleLaunchApp}
							size="default"
							className="w-full"
						>
							{translations.launch_app}
						</Button>
					</div>
				</Dialog.Content>
			</Dialog.Portal>
		</Dialog.Root>
	);
}
