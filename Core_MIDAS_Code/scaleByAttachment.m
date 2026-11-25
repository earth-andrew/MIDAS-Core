function v = scaleByAttachment(value, scaler, modelParameters)
%scaleByAttachment  (Step 9, M5) A place's value adjusted for the agent's
%   attachment to it (scaler > 1 for attached places). The original
%   value * scaler makes a negative value more negative the more attached
%   the agent is. With placeAttachmentAdditive, value + |value|*(scaler-1)
%   is the same for positive values and always moves toward the place the
%   agent is attached to. -Inf (no feasible option) stays -Inf.
if isfield(modelParameters, 'placeAttachmentAdditive') && modelParameters.placeAttachmentAdditive > 0
    if isfinite(value)
        v = value + abs(value) * (scaler - 1);
    else
        v = value;
    end
else
    v = value * scaler;
end
end
