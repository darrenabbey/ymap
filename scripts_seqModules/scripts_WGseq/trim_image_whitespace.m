function trim_image_whitespace(img_path, pad_px)
	if exist(img_path, 'file') ~= 2
		return;
	end
	img = imread(img_path);
	% Find pixels that are not pure white (RGB < 255)
	non_white = any(img < 255, 3);
	[rows, cols] = find(non_white);
	if isempty(rows) || isempty(cols)
		return;
	end
	[H, W, ~] = size(img);
	r1 = max(1, min(rows) - pad_px);
	r2 = min(H, max(rows) + pad_px);
	c1 = max(1, min(cols) - pad_px);
	c2 = min(W, max(cols) + pad_px);
	imwrite(img(r1:r2, c1:c2, :), img_path);
end
