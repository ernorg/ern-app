"use client";

import { Head, Link, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface Config {
	id: number;
	name: string;
	value: string;
	description: string | null;
	tag: string | null;
	possible_values: string[] | null;
	created_at: string;
	updated_at: string;
}

interface PageProps {
	configs: Config[];
	[key: string]: unknown;
}

function AdminConfigs() {
	const page = usePage<PageProps>();
	const { configs } = page.props;

	// Group configs by tag
	const groupedConfigs = configs.reduce(
		(acc, config) => {
			const tag = config.tag || "Untagged";
			if (!acc[tag]) {
				acc[tag] = [];
			}
			acc[tag].push(config);
			return acc;
		},
		{} as Record<string, Config[]>,
	);

	const tags = Object.keys(groupedConfigs).sort();

	const titleize = (s: string) =>
		s.replace(/[_-]/g, " ").replace(/\b\w/g, (c) => c.toUpperCase());

	return (
		<>
			<Head title="Admin - Configs" />

			<Card>
				<CardHeader>
					<CardTitle>All Configs</CardTitle>
				</CardHeader>
				<CardContent>
					{configs.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No configs found
						</p>
					) : (
						<div className="space-y-8">
							{tags.map((tag) => (
								<div key={tag}>
									<h3 className="text-lg font-semibold mb-4 pb-2 border-b">
										{titleize(tag)}
									</h3>
									<div className="overflow-x-auto">
										<table className="w-full">
											<thead>
												<tr className="border-b">
													<th className="text-left py-3 px-4 font-semibold text-sm">
														Name
													</th>
													<th className="text-left py-3 px-4 font-semibold text-sm">
														Value
													</th>
													<th className="text-left py-3 px-4 font-semibold text-sm">
														Updated
													</th>
												</tr>
											</thead>
											<tbody>
												{groupedConfigs[tag].map((config) => (
													<tr
														key={config.id}
														className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
													>
														<td className="py-3 px-4">
															<Link
																href={`/admin/configs/${config.id}`}
																className="hover:underline"
															>
																<code className="text-sm font-mono">
																	{config.name}
																</code>
															</Link>
															{config.description && (
																<p className="text-xs text-muted-foreground mt-1">
																	{config.description}
																</p>
															)}
														</td>
														<td className="py-3 px-4">
															<code className="text-sm font-mono">
																{config.value}
															</code>
														</td>
														<td className="py-3 px-4 text-sm text-muted-foreground">
															{new Date(config.updated_at).toLocaleString()}
														</td>
													</tr>
												))}
											</tbody>
										</table>
									</div>
								</div>
							))}
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminConfigs.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminConfigs;
