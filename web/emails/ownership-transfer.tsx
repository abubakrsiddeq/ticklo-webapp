import { CTA, EmailLayout, H1, P } from "./layout";

export interface OwnershipTransferProps {
  kind: "request" | "accepted" | "declined";
  orgName: string;
  /** request: the owner asking; accepted / declined: the Member who answered */
  otherName: string;
  name: string;
  url: string;
}

// D-093: the owner hands the society over to a Member
export default function OwnershipTransferEmail(p: OwnershipTransferProps) {
  if (p.kind === "request") {
    return (
      <EmailLayout preview={`${p.otherName} wants to make you the owner of ${p.orgName}`}>
        <H1>Become the owner of {p.orgName}?</H1>
        <P>Hi {p.name},</P>
        <P>
          {p.otherName} wants to hand {p.orgName} over to you on TickLO. As the owner you manage the team, the payment accounts,
          the society head details and can cancel published events. {p.otherName} stays in the team as a Member.
        </P>
        <P>Open your society dashboard to accept or decline.</P>
        <CTA href={p.url}>Open dashboard</CTA>
        <P muted>This request expires in 7 days. Nothing changes until you accept.</P>
      </EmailLayout>
    );
  }
  const accepted = p.kind === "accepted";
  return (
    <EmailLayout preview={`${p.otherName} ${accepted ? "is now the owner of" : "declined to become the owner of"} ${p.orgName}`}>
      <H1>{accepted ? `${p.otherName} is now the owner` : `${p.otherName} declined`}</H1>
      <P>Hi {p.name},</P>
      {accepted ? (
        <P>
          {p.otherName} accepted, so they are now the owner of {p.orgName} on TickLO. You are still in the team as a Member and can keep
          running events.
        </P>
      ) : (
        <P>
          {p.otherName} declined to become the owner of {p.orgName}. You are still the owner. You can pick someone else on the Team page.
        </P>
      )}
      <CTA href={p.url}>Open TickLO</CTA>
    </EmailLayout>
  );
}
