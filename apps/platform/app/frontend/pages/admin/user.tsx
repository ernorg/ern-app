"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { ArrowLeft, ShieldPlus, ShieldSlash } from "@phosphor-icons/react";
import { type ReactNode, useCallback, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { apiFetch } from "@/lib/utils";

interface UserData {
	id: number;
	email: string;
	name: string | null;
	avatar_url: string | null;
	last_ip: string | null;
	last_sign_in_at: string | null;
	created_at: string;
	updated_at: string;
	roles: string[];
	alert_subscriptions: string[];
	telegram_user_id: string | null;
	telegram_username: string | null;
	telegram_first_name: string | null;
	telegram_synced_at: string | null;
	wallet_address: string | null;
	display_name: string | null;
	linear_id: string | null;
	linear_name: string | null;
	github_login: string | null;
}

interface RoleOption {
	id: number;
	name: string;
}

interface IdentityData {
	uid: string;
	name: string | null;
	email: string | null;
	avatar_url: string | null;
}

interface CurrentUser {
	id: number;
}

interface AlertDeliveryContractEvent {
	id: number;
	event_name: string;
	transaction_hash: string;
	block_number: number;
}

interface AlertDeliveryData {
	id: number;
	alert_type: string;
	channel: string | null;
	status: string;
	error_message: string | null;
	delivered_at: string | null;
	created_at: string;
	contract_event: AlertDeliveryContractEvent | null;
}

interface Pagination {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	user: UserData;
	identities: Record<string, IdentityData>;
	all_roles: RoleOption[];
	alert_subscription_options: string[];
	alert_deliveries: AlertDeliveryData[];
	alert_deliveries_pagination: Pagination;
	current_user?: CurrentUser;
	admin?: boolean;
	[key: string]: unknown;
}

const MANAGEABLE_ROLE_NAMES = ["admin", "member", "copywriter", "deployer"];

function DetailRow({
	label,
	value,
}: {
	label: string;
	value: React.ReactNode;
}) {
	return (
		<div className="flex flex-col gap-1 border-b py-3 last:border-b-0">
			<span className="font-medium text-muted-foreground text-sm">{label}</span>
			<div className="flex items-center gap-2">
				{typeof value === "string" ? (
					<span className="break-all text-sm">{value}</span>
				) : (
					value
				)}
			</div>
		</div>
	);
}

function IntegrationCard({
	label,
	linked,
	detail,
	readOnly,
	onLink,
	onUnlink,
}: {
	label: string;
	linked: boolean;
	detail?: string | null;
	readOnly?: boolean;
	onLink?: () => void;
	onUnlink?: () => void;
}) {
	return (
		<Card>
			<CardContent className="flex items-center justify-between py-4">
				<div className="min-w-0">
					<div className="flex items-center gap-2">
						<p className="text-sm font-medium">{label}</p>
						<Badge variant={linked ? "success" : "outline"}>
							{linked ? "Connected" : "Not connected"}
						</Badge>
					</div>
					{linked && detail && (
						<p className="mt-1 truncate text-xs text-muted-foreground">
							{detail}
						</p>
					)}
				</div>
				{!readOnly && (
					<div className="ml-4 shrink-0">
						{linked
							? onUnlink && (
									<Button size="sm" variant="soft" onClick={onUnlink}>
										Unlink
									</Button>
								)
							: onLink && (
									<Button size="sm" variant="soft" onClick={onLink}>
										Connect
									</Button>
								)}
					</div>
				)}
			</CardContent>
		</Card>
	);
}

function WalletCard({
	initialWallet,
	readOnly,
}: {
	initialWallet: string | null;
	readOnly?: boolean;
}) {
	const [wallet, setWallet] = useState(initialWallet ?? "");
	const [isSaving, setIsSaving] = useState(false);
	const isDirty = wallet !== (initialWallet ?? "");

	const handleSave = useCallback(async () => {
		setIsSaving(true);
		try {
			await apiFetch("/admin/profile", {
				method: "PATCH",
				body: JSON.stringify({ walletAddress: wallet || null }),
			});
			router.reload();
		} catch {
			alert("Failed to update wallet");
		} finally {
			setIsSaving(false);
		}
	}, [wallet]);

	return (
		<Card>
			<CardContent className="py-4">
				<div className="flex items-center gap-2 mb-3">
					<p className="text-sm font-medium">Wallet</p>
					<Badge variant={initialWallet ? "success" : "outline"}>
						{initialWallet ? "Connected" : "Not connected"}
					</Badge>
				</div>
				{readOnly ? (
					initialWallet && (
						<p className="truncate font-mono text-xs text-muted-foreground">
							{initialWallet}
						</p>
					)
				) : (
					<div className="flex items-center gap-2">
						<Input
							placeholder="0x..."
							value={wallet}
							onChange={(e) => setWallet(e.target.value)}
							className="font-mono text-xs"
						/>
						<Button
							size="sm"
							variant="soft"
							disabled={isSaving || !isDirty}
							onClick={() => void handleSave()}
						>
							{isSaving ? "Saving..." : "Save"}
						</Button>
					</div>
				)}
			</CardContent>
		</Card>
	);
}

function AdminUser() {
	const { user, identities, all_roles, current_user, admin } =
		usePage<PageProps>().props;
	const isAdmin = admin === true;
	const isOwnProfile = current_user?.id === user.id;

	const handleAddRole = (roleName: string) => {
		router.post(
			`/admin/team/${user.id}/add_role`,
			{ role: roleName },
			{
				preserveScroll: true,
			},
		);
	};

	const handleRemoveRole = (roleName: string) => {
		if (!confirm(`Remove the "${roleName}" role from ${user.email}?`)) {
			return;
		}
		router.delete(`/admin/team/${user.id}/remove_role`, {
			data: { role: roleName },
			preserveScroll: true,
		});
	};

	const allRolesByName = new Map(all_roles.map((role) => [role.name, role]));
	const manageableRoles: RoleOption[] = MANAGEABLE_ROLE_NAMES.map(
		(roleName) => {
			const role = allRolesByName.get(roleName);
			return role ?? { id: -(roleName.length + 1), name: roleName };
		},
	);
	const currentManageableRoles = user.roles.filter((roleName) =>
		MANAGEABLE_ROLE_NAMES.includes(roleName),
	);
	const assignableRoles = manageableRoles.filter(
		(role) => !currentManageableRoles.includes(role.name),
	);

	return (
		<>
			<Head title={`Admin - User: ${user.name || user.email}`} />

			<div className="mb-4">
				<Link href="/admin/team">
					<Button
						className="gap-2"
						data-admin-allowed
						size="sm"
						variant="ghost"
					>
						<ArrowLeft className="size-4" />
						Back to Team Members
					</Button>
				</Link>
			</div>

			{/* User Details */}
			<Card>
				<CardHeader>
					<div className="flex items-center gap-4">
						{user.avatar_url ? (
							<img
								alt={user.name ?? user.email}
								className="h-12 w-12 shrink-0 rounded-full"
								height={48}
								referrerPolicy="no-referrer"
								src={user.avatar_url}
								width={48}
							/>
						) : (
							<div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-muted font-medium text-lg text-muted-foreground">
								{(user.name ?? user.email).charAt(0).toUpperCase()}
							</div>
						)}
						<div>
							<CardTitle>{user.name || user.email}</CardTitle>
							{user.name && (
								<p className="text-muted-foreground text-sm">{user.email}</p>
							)}
						</div>
					</div>
				</CardHeader>
				<CardContent>
					<div className="grid gap-0 md:grid-cols-2 md:gap-8">
						<div>
							<DetailRow label="ID" value={user.id.toString()} />
							<DetailRow label="Email" value={user.email} />
							<DetailRow
								label="Name"
								value={
									user.name || (
										<span className="text-muted-foreground italic">
											Not set
										</span>
									)
								}
							/>
							<DetailRow
								label="Roles"
								value={
									<div className="space-y-3">
										{currentManageableRoles.length === 0 ? (
											<p className="text-muted-foreground text-sm">
												No roles assigned
											</p>
										) : (
											<div className="flex flex-wrap gap-2">
												{currentManageableRoles.map((role) => (
													<div className="flex items-center gap-1" key={role}>
														<Badge
															variant={
																role === "admin"
																	? "default"
																	: role === "copywriter"
																		? "warning"
																		: role === "deployer"
																			? "outline"
																			: "secondary"
															}
														>
															{role}
														</Badge>
														<Button
															className="size-6 text-destructive hover:bg-destructive/10 hover:text-destructive"
															disabled={!isAdmin}
															onClick={() => handleRemoveRole(role)}
															size="icon"
															variant="ghost"
														>
															<ShieldSlash className="size-3" />
														</Button>
													</div>
												))}
											</div>
										)}

										{assignableRoles.length > 0 && (
											<div className="flex flex-wrap gap-2">
												{assignableRoles.map((role) => (
													<Button
														className="gap-1.5"
														disabled={!isAdmin}
														key={role.id}
														onClick={() => handleAddRole(role.name)}
														size="sm"
														variant="soft"
													>
														<ShieldPlus className="size-3" />
														{role.name}
													</Button>
												))}
											</div>
										)}
									</div>
								}
							/>
						</div>
						<div>
							<DetailRow
								label="Last Sign In"
								value={
									user.last_sign_in_at ? (
										new Date(user.last_sign_in_at).toLocaleString()
									) : (
										<span className="text-muted-foreground italic">Never</span>
									)
								}
							/>
							<DetailRow
								label="Last IP"
								value={
									user.last_ip || (
										<span className="text-muted-foreground italic">
											No IP recorded
										</span>
									)
								}
							/>
							<DetailRow
								label="Created"
								value={new Date(user.created_at).toLocaleString()}
							/>
							<DetailRow
								label="Updated"
								value={new Date(user.updated_at).toLocaleString()}
							/>
						</div>
					</div>
				</CardContent>
			</Card>

			{(isOwnProfile || isAdmin) && (
				<div className="space-y-2">
					<h2 className="text-lg font-semibold">Integrations</h2>
					<div className="grid gap-3 sm:grid-cols-2">
						<IntegrationCard
							label="Google"
							linked={!!identities.google_oauth2}
							detail={identities.google_oauth2?.email || user.email}
							readOnly
						/>
						<IntegrationCard
							label="Telegram"
							linked={!!user.telegram_user_id}
							detail={
								user.telegram_username
									? `@${user.telegram_username}`
									: user.telegram_user_id
							}
							readOnly={!isOwnProfile}
							onLink={() => {
								const popup = window.open("", "_blank");
								apiFetch("/admin/integrations/telegram/link-token", {
									method: "POST",
								})
									.then((r) => r.json())
									.then((res) => {
										if (popup) {
											popup.location.href = res.data.deepLinkUrl;
										} else {
											window.location.assign(res.data.deepLinkUrl);
										}
									})
									.catch(() => {
										popup?.close();
										alert("Failed to create link token");
									});
							}}
							onUnlink={() => {
								if (!confirm("Unlink Telegram?")) return;
								apiFetch("/admin/integrations/telegram", {
									method: "DELETE",
								}).then(() => router.reload());
							}}
						/>
						<IntegrationCard
							label="Linear"
							linked={!!identities.linear}
							detail={user.linear_name || identities.linear?.name}
							readOnly={!isOwnProfile}
							onLink={() => {
								const form = document.createElement("form");
								form.method = "POST";
								form.action = "/auth/linear";
								const csrfInput = document.createElement("input");
								csrfInput.type = "hidden";
								csrfInput.name = "authenticity_token";
								csrfInput.value =
									document.querySelector<HTMLMetaElement>(
										'meta[name="csrf-token"]',
									)?.content ?? "";
								form.appendChild(csrfInput);
								document.body.appendChild(form);
								form.submit();
							}}
							onUnlink={() => {
								if (!confirm("Unlink Linear?")) return;
								apiFetch("/admin/integrations/linear", {
									method: "DELETE",
								}).then(() => router.reload());
							}}
						/>
						<IntegrationCard
							label="GitHub"
							linked={!!identities.github}
							detail={user.github_login || identities.github?.name}
							readOnly={!isOwnProfile}
							onLink={() => {
								const form = document.createElement("form");
								form.method = "POST";
								form.action = "/auth/github";
								const csrfInput = document.createElement("input");
								csrfInput.type = "hidden";
								csrfInput.name = "authenticity_token";
								csrfInput.value =
									document.querySelector<HTMLMetaElement>(
										'meta[name="csrf-token"]',
									)?.content ?? "";
								form.appendChild(csrfInput);
								document.body.appendChild(form);
								form.submit();
							}}
						/>
						<WalletCard
							initialWallet={user.wallet_address}
							readOnly={!isOwnProfile}
						/>
					</div>
				</div>
			)}
		</>
	);
}

AdminUser.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminUser;
