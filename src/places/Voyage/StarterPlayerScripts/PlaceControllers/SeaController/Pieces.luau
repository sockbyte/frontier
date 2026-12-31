--!strict
--!native
-- What's left of triangles that something has been cut out of.

-- Convex. Its corners are given as how much they are of each of the triangle's own.
export type Piece = { Vector3 }

local Pieces = {}

Pieces.Whole = { { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } } :: { Piece }

-- Splits a piece along a line, given how far each of its triangle's corners is out from it. Only
-- the first `size` corners count. Fills in `outside` and `inside`, and returns their sizes: they can
-- have more in them from before, as making new ones is slow.
function Pieces.Split(piece: Piece, size: number, side: Vector3, outside: Piece, inside: Piece): (number, number)
	local outs, ins = 0, 0
	local last = piece[size]
	local lastOut = side:Dot(last)
	for i = 1, size do
		local corner = piece[i]
		local out = side:Dot(corner)
		if (out > 0) ~= (lastOut > 0) then
			local between = last:Lerp(corner, lastOut / (lastOut - out))
			outs += 1
			ins += 1
			outside[outs], inside[ins] = between, between
		end
		if out > 0 then
			outs += 1
			outside[outs] = corner
		else
			ins += 1
			inside[ins] = corner
		end
		last, lastOut = corner, out
	end
	return outs, ins
end

return Pieces
