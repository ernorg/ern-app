import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";
import {
	Sheet,
	SheetContent,
	SheetDescription,
	SheetFooter,
	SheetHeader,
	SheetTitle,
	SheetTrigger,
} from "@ui/components/ui/sheet";

const meta = {
	title: "Components/Feedback/Sheet",
	component: Sheet,
} satisfies Meta<typeof Sheet>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<Sheet>
			<SheetTrigger render={<Button variant="soft" />}>Open Sheet</SheetTrigger>
			<SheetContent>
				<SheetHeader>
					<SheetTitle>Sheet Title</SheetTitle>
					<SheetDescription>
						This is a sheet description. It slides in from the side.
					</SheetDescription>
				</SheetHeader>
				<div className="p-4">
					<p>Sheet content goes here.</p>
				</div>
				<SheetFooter>
					<Button>Save changes</Button>
				</SheetFooter>
			</SheetContent>
		</Sheet>
	),
};

export const Sides: Story = {
	render: () => (
		<div className="flex gap-2">
			<Sheet>
				<SheetTrigger render={<Button variant="soft" />}>Left</SheetTrigger>
				<SheetContent side="left">
					<SheetHeader>
						<SheetTitle>Left Sheet</SheetTitle>
						<SheetDescription>
							This sheet slides in from the left.
						</SheetDescription>
					</SheetHeader>
				</SheetContent>
			</Sheet>
			<Sheet>
				<SheetTrigger render={<Button variant="soft" />}>Right</SheetTrigger>
				<SheetContent side="right">
					<SheetHeader>
						<SheetTitle>Right Sheet</SheetTitle>
						<SheetDescription>
							This sheet slides in from the right.
						</SheetDescription>
					</SheetHeader>
				</SheetContent>
			</Sheet>
			<Sheet>
				<SheetTrigger render={<Button variant="soft" />}>Top</SheetTrigger>
				<SheetContent side="top">
					<SheetHeader>
						<SheetTitle>Top Sheet</SheetTitle>
						<SheetDescription>
							This sheet slides in from the top.
						</SheetDescription>
					</SheetHeader>
				</SheetContent>
			</Sheet>
			<Sheet>
				<SheetTrigger render={<Button variant="soft" />}>Bottom</SheetTrigger>
				<SheetContent side="bottom">
					<SheetHeader>
						<SheetTitle>Bottom Sheet</SheetTitle>
						<SheetDescription>
							This sheet slides in from the bottom.
						</SheetDescription>
					</SheetHeader>
				</SheetContent>
			</Sheet>
		</div>
	),
};
