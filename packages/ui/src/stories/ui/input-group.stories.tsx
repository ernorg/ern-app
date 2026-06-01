import { MagnifyingGlass } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	InputGroup,
	InputGroupAddon,
	InputGroupInput,
} from "@ui/components/ui/input-group";

const meta = {
	title: "Components/Forms/Input Group",
	component: InputGroup,
} satisfies Meta<typeof InputGroup>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<InputGroup className="w-64">
			<InputGroupAddon align="inline-start">
				<MagnifyingGlass />
			</InputGroupAddon>
			<InputGroupInput placeholder="Search..." />
		</InputGroup>
	),
};
