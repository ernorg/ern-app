import type { Meta, StoryObj } from "@storybook/react-vite";
import { Field, FieldDescription, FieldLabel } from "@ui/components/ui/field";
import { Input } from "@ui/components/ui/input";

const meta = {
	title: "Components/Forms/Field",
	component: Field,
} satisfies Meta<typeof Field>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Field {...args} className="w-80">
			<FieldLabel>Email</FieldLabel>
			<Input placeholder="Enter your email" type="email" />
			<FieldDescription>We'll never share your email.</FieldDescription>
		</Field>
	),
};
