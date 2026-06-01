import { usePage } from "@inertiajs/react";
import { type ReactNode, useCallback, useEffect, useRef } from "react";
import { AdminSidebar } from "@/components/admin-sidebar";
import type { AdminTranslations } from "@/lib/types";
import { cn } from "@/lib/utils";

const DISABLED_SELECTOR =
	'button:not([data-admin-allowed]), [role="button"]:not([data-admin-allowed])';
const INPUT_SELECTOR =
	"input:not([data-admin-allowed]), textarea:not([data-admin-allowed]), select:not([data-admin-allowed])";

interface LayoutProps {
	children: ReactNode;
}

interface AdminLayoutProps {
	admin?: boolean;
	can_edit?: boolean;
	translations: AdminTranslations;
	[key: string]: unknown;
}

export default function AdminLayout({ children }: LayoutProps) {
	const { translations, admin, can_edit } = usePage<AdminLayoutProps>().props;
	const isAdmin = admin === true || can_edit === true;
	const contentRef = useRef<HTMLDivElement>(null);

	const applyReadOnlyRestrictions = useCallback(() => {
		if (!contentRef.current) return;
		contentRef.current.querySelectorAll(DISABLED_SELECTOR).forEach((el) => {
			(el as HTMLElement).dataset.adminRestricted = "";
		});
		contentRef.current.querySelectorAll(INPUT_SELECTOR).forEach((el) => {
			(el as HTMLInputElement).disabled = true;
			(el as HTMLElement).dataset.adminRestricted = "";
		});
	}, []);

	useEffect(() => {
		const content = contentRef.current;
		if (!content) return;
		if (isAdmin) {
			content.querySelectorAll("[data-admin-restricted]").forEach((el) => {
				delete (el as HTMLElement).dataset.adminRestricted;
			});
			content.querySelectorAll(INPUT_SELECTOR).forEach((el) => {
				(el as HTMLInputElement).disabled = false;
			});
			return;
		}
		applyReadOnlyRestrictions();
		const observer = new MutationObserver(applyReadOnlyRestrictions);
		observer.observe(content, { childList: true, subtree: true });
		return () => observer.disconnect();
	}, [isAdmin, applyReadOnlyRestrictions]);

	const blockInteraction = useCallback(
		(e: React.SyntheticEvent) => {
			if (isAdmin) return;
			const el = e.target as HTMLElement;
			const isBlockedButton = el.closest(DISABLED_SELECTOR);
			const isBlockedInput = el.closest(INPUT_SELECTOR);
			if (isBlockedButton || isBlockedInput) {
				e.preventDefault();
				e.stopPropagation();
			}
		},
		[isAdmin],
	);

	return (
		<div className="min-h-screen bg-background">
			<AdminSidebar translations={translations} />
			<main
				className={cn(
					"md:ml-64 p-4 md:p-8",
					!isAdmin && [
						"[&_button:not([data-admin-allowed])]:cursor-not-allowed [&_button:not([data-admin-allowed])]:opacity-60",
						"[&_[role='button']:not([data-admin-allowed])]:cursor-not-allowed [&_[role='button']:not([data-admin-allowed])]:opacity-60",
						"[&_input:not([data-admin-allowed])]:cursor-not-allowed [&_input:not([data-admin-allowed])]:opacity-60",
						"[&_textarea:not([data-admin-allowed])]:cursor-not-allowed [&_textarea:not([data-admin-allowed])]:opacity-60",
						"[&_select:not([data-admin-allowed])]:cursor-not-allowed [&_select:not([data-admin-allowed])]:opacity-60",
					],
				)}
				onClickCapture={blockInteraction}
				onPointerDownCapture={blockInteraction}
				onSubmitCapture={blockInteraction}
				onChangeCapture={blockInteraction}
				onInputCapture={blockInteraction}
			>
				<div
					ref={contentRef}
					className="mx-auto max-w-7xl xl:max-w-[112rem] 2xl:max-w-[140rem] space-y-8"
				>
					{children}
				</div>
			</main>
		</div>
	);
}
