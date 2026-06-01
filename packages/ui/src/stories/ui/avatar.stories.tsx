import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Avatar,
	AvatarFallback,
	AvatarGroup,
	AvatarImage,
} from "@ui/components/ui/avatar";

const meta = {
	title: "Components/Display/Avatar",
	component: Avatar,
	args: {
		size: "default",
	},
	argTypes: {
		size: {
			control: "select",
			options: ["xs", "sm", "default", "lg", "xl"],
			description: "The size of the avatar",
		},
	},
} satisfies Meta<typeof Avatar>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Avatar {...args}>
			<AvatarImage alt="@shadcn" src="https://github.com/shadcn.png" />
			<AvatarFallback>CN</AvatarFallback>
		</Avatar>
	),
};

export const Sizes: Story = {
	render: () => (
		<div className="flex items-center gap-4">
			<Avatar size="xs">
				<AvatarFallback>XS</AvatarFallback>
			</Avatar>
			<Avatar size="sm">
				<AvatarFallback>SM</AvatarFallback>
			</Avatar>
			<Avatar size="default">
				<AvatarFallback>MD</AvatarFallback>
			</Avatar>
			<Avatar size="lg">
				<AvatarFallback>LG</AvatarFallback>
			</Avatar>
			<Avatar size="xl">
				<AvatarFallback>XL</AvatarFallback>
			</Avatar>
		</div>
	),
};

export const WithFallback: Story = {
	render: () => (
		<div className="flex items-center gap-4">
			<Avatar>
				<AvatarImage alt="@shadcn" src="https://github.com/shadcn.png" />
				<AvatarFallback>CN</AvatarFallback>
			</Avatar>
			<Avatar>
				<AvatarFallback>JD</AvatarFallback>
			</Avatar>
		</div>
	),
};

export const Group: Story = {
	render: () => (
		<AvatarGroup>
			<Avatar>
				<AvatarFallback>A</AvatarFallback>
			</Avatar>
			<Avatar>
				<AvatarFallback>B</AvatarFallback>
			</Avatar>
			<Avatar>
				<AvatarFallback>C</AvatarFallback>
			</Avatar>
		</AvatarGroup>
	),
};
