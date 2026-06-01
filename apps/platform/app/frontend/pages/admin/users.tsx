"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { MagnifyingGlass } from "@phosphor-icons/react";
import { type ReactNode, useEffect, useRef, useState } from "react";
import { Badge, Card, CardContent, CardHeader, CardTitle, Input } from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface User {
	id: number;
	email: string;
	name: string | null;
	avatar_url: string | null;
	last_sign_in_at: string | null;
	created_at: string;
	roles: string[];
}

interface PageProps {
	users: User[];
	search: string;
	[key: string]: unknown;
}

function AdminUsers() {
	const page = usePage<PageProps>();
	const { users, search: initialSearch } = page.props;
	const [searchQuery, setSearchQuery] = useState(initialSearch);
	const searchInputRef = useRef<HTMLInputElement>(null);

	useEffect(() => {
		setSearchQuery(initialSearch);
	}, [initialSearch]);

	const handleSearch = () => {
		router.get(
			"/admin/team",
			{
				search: searchQuery || undefined,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
		if (e.key === "Enter") {
			e.preventDefault();
			e.stopPropagation();
			handleSearch();
		}
	};

	return (
		<>
			<Head title="Admin - Team Members" />

			<Card>
				<CardHeader>
					<div className="flex items-center justify-between">
						<CardTitle>Team Members ({users.length})</CardTitle>
						<div className="relative w-full max-w-md">
							<MagnifyingGlass className="absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
							<Input
								ref={searchInputRef}
								type="text"
								placeholder="Search by email or name... (Press Enter)"
								value={searchQuery}
								onChange={(e) => setSearchQuery(e.target.value)}
								onKeyDown={handleKeyDown}
								className="pl-9"
							/>
						</div>
					</div>
				</CardHeader>
				<CardContent>
					{users.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							{searchQuery
								? "No users found matching your search"
								: "No users found"}
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-3 px-4 font-semibold text-sm">
											User
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Email
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Roles
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Last Sign In
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Created
										</th>
									</tr>
								</thead>
								<tbody>
									{users.map((user) => (
										<tr
											key={user.id}
											className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
										>
											<td className="py-3 px-4">
												<Link
													href={`/admin/team/${user.id}`}
													className="flex items-center gap-3 hover:underline"
												>
													{user.avatar_url ? (
														<img
															src={user.avatar_url}
															alt={user.name ?? user.email}
															className="h-8 w-8 shrink-0 rounded-full"
															referrerPolicy="no-referrer"
														/>
													) : (
														<div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-muted text-xs font-medium text-muted-foreground">
															{(user.name ?? user.email)
																.charAt(0)
																.toUpperCase()}
														</div>
													)}
													<span className="text-sm font-medium">
														{user.name || (
															<span className="text-muted-foreground italic">
																No name
															</span>
														)}
													</span>
												</Link>
											</td>
											<td className="py-3 px-4">
												<code className="text-sm">{user.email}</code>
											</td>
											<td className="py-3 px-4">
												<div className="flex flex-wrap gap-1">
													{user.roles.map((role) => (
														<Badge
															key={role}
															variant={
																role === "admin" ? "default" : "secondary"
															}
														>
															{role}
														</Badge>
													))}
												</div>
											</td>
											<td className="py-3 px-4">
												{user.last_sign_in_at ? (
													<span className="text-sm text-muted-foreground">
														{new Date(
															user.last_sign_in_at,
														).toLocaleDateString()}
													</span>
												) : (
													<span className="text-sm text-muted-foreground">
														—
													</span>
												)}
											</td>
											<td className="py-3 px-4 text-sm text-muted-foreground">
												{new Date(user.created_at).toLocaleDateString()}
											</td>
										</tr>
									))}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminUsers.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminUsers;
