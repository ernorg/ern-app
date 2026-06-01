import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Combobox,
	ComboboxContent,
	ComboboxEmpty,
	ComboboxInput,
	ComboboxItem,
	ComboboxList,
} from "@ui/components/ui/combobox";

const meta = {
	title: "Components/Forms/Combobox",
	component: Combobox,
} satisfies Meta<typeof Combobox>;

export default meta;
type Story = StoryObj<typeof meta>;

const fruits = [
	{ value: "apple", label: "Apple" },
	{ value: "banana", label: "Banana" },
	{ value: "cherry", label: "Cherry" },
	{ value: "grape", label: "Grape" },
	{ value: "orange", label: "Orange" },
];

export const Default: Story = {
	render: () => (
		<Combobox>
			<ComboboxInput className="w-48" placeholder="Select a fruit..." />
			<ComboboxContent>
				<ComboboxList>
					{fruits.map((fruit) => (
						<ComboboxItem key={fruit.value} value={fruit.value}>
							{fruit.label}
						</ComboboxItem>
					))}
				</ComboboxList>
				<ComboboxEmpty>No fruits found.</ComboboxEmpty>
			</ComboboxContent>
		</Combobox>
	),
};
