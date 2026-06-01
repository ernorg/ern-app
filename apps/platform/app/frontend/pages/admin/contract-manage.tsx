"use client";

import { Head, Link } from "@inertiajs/react";
import { ArrowLeft } from "@phosphor-icons/react";
import type { ReactNode } from "react";
import { Badge, Button } from "ui";
import { useAccount } from "wagmi";
import { V1Panel } from "@/components/admin/contract-manage/v1-panel";
import { V2Panel } from "@/components/admin/contract-manage/v2-panel";
import AdminLayout from "@/layouts/admin-layout";

export interface ManageContract {
	id: number;
	name: string;
	contract_version: 1 | 2;
	underlying_asset: string;
	counterparty_asset: string;
	decimals: number;
	address: string;
	underlying_address: string;
}

interface ManagePageProps {
	contract: ManageContract;
	chain_id: number;
	asset_managers: string[];
}

function ContractManage({ contract, asset_managers }: ManagePageProps) {
	const { isConnected } = useAccount();

	return (
		<>
			<Head title={`Admin - Manage: ${contract.name}`} />

			<div className="mb-4">
				<Link href={`/admin/contracts/${contract.id}`}>
					<Button
						variant="ghost"
						size="sm"
						className="gap-2"
						data-admin-allowed
					>
						<ArrowLeft className="size-4" />
						Back to Contract
					</Button>
				</Link>
			</div>

			<div className="space-y-4">
				<div className="flex flex-wrap items-center gap-3">
					<h1 className="text-2xl font-semibold">{contract.name}</h1>
					<Badge variant="outline">V{contract.contract_version}</Badge>
					<code className="font-mono text-sm text-muted-foreground">
						{contract.address}
					</code>
				</div>

				{contract.contract_version === 1 ? (
					<V1Panel contract={contract} walletConnected={isConnected} />
				) : (
					<V2Panel
						contract={contract}
						walletConnected={isConnected}
						assetManagers={asset_managers}
					/>
				)}
			</div>
		</>
	);
}

ContractManage.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default ContractManage;
