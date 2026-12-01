import type { Metadata } from "next";
import { pageMetadata } from "@/lib/seo";
import Link from "next/link";
import { UserX } from "lucide-react";
import { LegalPage, type LegalSection } from "@/components/legal/legal-page";
import { CONTACT } from "@/lib/site";

export const metadata: Metadata = pageMetadata({
  title: "Delete your TickLO account",
  description: "How to delete your TickLO account from the app, the website or by email, and what happens to your data.",
  path: "/account-deletion",
});

// D-108: Google Play's Data safety form needs a public web page about account deletion
// (no login needed to read it). Same rules as request_account_deletion (AUTH-08).
const SUMMARY = [
  "You can delete your account from the TickLO app, the website or by email.",
  "We remove your profile and sign in details.",
  "Tickets for upcoming events stop working.",
  "Payment screenshots and student card photos are deleted 90 days after the event.",
  "Records a society or the law needs for payments may be kept.",
];

const SECTIONS: LegalSection[] = [
  {
    id: "in-the-app",
    title: "In the TickLO app",
    body: (
      <ol>
        <li>Open the TickLO app and log in.</li>
        <li>
          Go to the <strong>Account</strong> tab.
        </li>
        <li>
          Tap <strong>Delete my account</strong>, then <strong>Request deletion</strong>.
        </li>
      </ol>
    ),
  },
  {
    id: "on-the-website",
    title: "On the website",
    body: (
      <ol>
        <li>
          <Link href="/login?next=%2Fme%2Fprofile">Log in</Link> to TickLO.
        </li>
        <li>
          Open <Link href="/me/profile">your profile</Link>.
        </li>
        <li>
          Tap <strong>Request account deletion</strong> and confirm.
        </li>
      </ol>
    ),
  },
  {
    id: "by-email",
    title: "By email (if you cannot log in)",
    body: (
      <p>
        Write to <a href={`mailto:${CONTACT.supportEmail}?subject=Delete%20my%20TickLO%20account`}>{CONTACT.supportEmail}</a>{" "}
        from the email address of your TickLO account with the subject &quot;Delete my TickLO account&quot;. We may ask you to
        confirm that the account is yours.
      </p>
    ),
  },
  {
    id: "what-happens",
    title: "What happens next",
    body: (
      <>
        <p>
          We process requests as soon as we can, usually within a few days and always within 30 days, and email you when it
          is done.
        </p>
        <ul>
          <li>
            <strong>Deleted:</strong> your profile (name, phone, university, photo) and your sign in details, including a
            Google or Apple sign in.
          </li>
          <li>
            <strong>Stop working:</strong> your tickets for upcoming events. Cancel or finish open bookings first if you
            still want to attend.
          </li>
          <li>
            <strong>Deleted later:</strong> payment screenshots and student card photos are deleted 90 days after the event,
            as for every account.
          </li>
          <li>
            <strong>Kept:</strong> records of orders, tickets and check-ins that a society or the law needs for payments and
            disputes. They are no longer linked to an active account.
          </li>
          <li>
            <strong>On your phone:</strong> logging out of the app deletes the tickets saved on it. Uninstall the app to
            remove it completely.
          </li>
        </ul>
        <p>
          More about your data is in the <Link href="/privacy">privacy policy</Link>.
        </p>
      </>
    ),
  },
];

export default function AccountDeletionPage() {
  return (
    <LegalPage
      eyebrow="Your account"
      icon={UserX}
      title="Delete your TickLO account"
      intro="TickLO (by BKR Tech Solutions) lets you delete your account at any time. Here is how, and what happens to your data."
      summary={SUMMARY}
      sections={SECTIONS}
    />
  );
}
