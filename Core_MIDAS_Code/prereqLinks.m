function [stack, complete] = prereqLinks(prereqs)
%prereqLinks  Splits the prerequisite matrix into its two kinds of link.
%   prereqs(B, A) is nonzero when livelihood B requires livelihood A:
%     1 = STACK     A is held alongside B. B grows the same enterprise
%                   (e.g. Ag 1 -> Ag 2, or Bangladesh's Q1..Q4 of a crop).
%                   Drawing B brings A in with it, both access costs count,
%                   and B can't be kept without A.
%     2 = COMPLETE  A must be completed (certified) before B can be taken,
%                   and may then be dropped (e.g. School -> Skilled).
%   The diagonal (each layer 'requires' itself) is ignored.
%   Returns two logical matrices with the same orientation as prereqs.

P = full(prereqs);
P(logical(eye(size(P)))) = 0;
stack = P == 1;
complete = P == 2;
end
