import { CaretDown } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";
import {
	Collapsible,
	CollapsibleContent,
	CollapsibleTrigger,
} from "@ui/components/ui/collapsible";

const meta = {
	title: "Components/Layout/Collapsible",
	component: Collapsible,
} satisfies Meta<typeof Collapsible>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<Collapsible className="w-80 space-y-2">
			<div className="flex items-center justify-between space-x-4">
				<h4 className="font-semibold text-sm">Toggle section</h4>
				<CollapsibleTrigger render={<Button size="icon-sm" variant="ghost" />}>
					<CaretDown />
					<span className="sr-only">Toggle</span>
				</CollapsibleTrigger>
			</div>
			<div className="rounded-md border px-4 py-2 text-sm">
				Always visible content
			</div>
			<CollapsibleContent className="space-y-2">
				<div className="rounded-md border px-4 py-2 text-sm">
					Hidden content 1
				</div>
				<div className="rounded-md border px-4 py-2 text-sm">
					Hidden content 2
				</div>
			</CollapsibleContent>
		</Collapsible>
	),
};
