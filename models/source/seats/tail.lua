for _, seats in GunSeats do
	for _, seat in seats do
		if seat.hide then
			table.freeze(seat.hide)
		end
		table.freeze(seat)
	end
	table.freeze(seats)
end

return table.freeze(GunSeats)
