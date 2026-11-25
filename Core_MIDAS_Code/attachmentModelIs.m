function tf = attachmentModelIs(modelParameters, name)
%attachmentModelIs  (Step 10) True when place attachment is on
%   (placeAttachmentFlag 1) and uses model NAME: 'exposure' (default;
%   updateAttachment + homeValue) or 'legacy' (updatePlaceAttachment +
%   scaleByAttachment, the model before 21 Nov 2026).
tf = false;
if ~isfield(modelParameters, 'placeAttachmentFlag') || modelParameters.placeAttachmentFlag ~= 1, return; end
model = 'exposure';
if isfield(modelParameters, 'placeAttachmentModel'), model = modelParameters.placeAttachmentModel; end
tf = strcmp(model, name);
end
