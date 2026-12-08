import "server-only";
import * as ambassadors from "@/app/org/_actions/ambassadors";
import * as events from "@/app/org/_actions/events";
import * as invite from "@/app/org/_actions/invite";
import * as manage from "@/app/org/_actions/manage";
import * as org from "@/app/org/_actions/org";
import * as printSales from "@/app/org/_actions/print-sales";
import * as print from "@/app/org/_actions/print";
import * as sessions from "@/app/org/_actions/sessions";
import * as admin from "@/app/admin/actions";
import * as control from "@/app/admin/control-actions";

// eslint-disable-next-line @typescript-eslint/no-explicit-any
type AnyAction = (...args: any[]) => Promise<unknown>;

/**
 * D-133: the website actions the Flutter app may run through /api/app/action,
 * by name. Each one is the exact function the website's forms call: it checks
 * who may do it (society role or TickLO admin), validates its input, writes,
 * sends emails and logs, as on the website. Only names listed here can run.
 */
export const APP_ACTIONS: Record<string, AnyAction> = {
  // Society (organizer dashboard)
  "org.create": org.createOrganization,
  "org.update": org.updateOrganization,
  "org.updateHead": org.updateOrgHead,
  "org.resubmit": org.resubmitOrganization,
  "org.setReferral": org.setOrgReferral,
  "org.acceptInvite": invite.acceptInvite,
  // Team and payment accounts
  "team.invite": manage.inviteMember,
  "team.revokeInvite": manage.revokeInvite,
  "team.changeRole": manage.changeMemberRole,
  "team.remove": manage.removeMember,
  "team.leave": manage.leaveOrg,
  "team.requestTransfer": manage.requestOwnerTransfer,
  "team.cancelTransfer": manage.cancelOwnerTransfer,
  "team.respondTransfer": manage.respondOwnerTransfer,
  "accounts.save": manage.savePaymentAccount,
  "accounts.setActive": manage.setPaymentAccountActive,
  // Payments, attendees, gate volunteers
  "orders.approve": manage.approveOrder,
  "orders.reject": manage.rejectOrder,
  "orders.proofUrls": manage.proofFileUrls,
  "attendees.checkIn": manage.manualCheckIn,
  "attendees.undoCheckIn": manage.undoCheckIn,
  "scanners.assign": manage.assignScanner,
  "scanners.unassign": manage.unassignScanner,
  "scanners.setSessions": sessions.setScannerSessions,
  // Events
  "events.create": events.createEvent,
  "events.update": events.updateEvent,
  "events.saveTicketType": events.saveTicketType,
  "events.deleteTicketType": events.deleteTicketType,
  "events.setAccounts": events.setEventAccounts,
  "events.submit": events.submitEvent,
  "events.cancel": events.cancelEvent,
  "events.deleteDraft": events.deleteDraftEvent,
  "events.duplicate": events.duplicateEvent,
  "events.moveToFestival": events.moveEventToFestival,
  // Festival sessions and competitions
  "sessions.save": sessions.saveSession,
  "sessions.delete": sessions.deleteSession,
  "sessions.moveToEvent": sessions.moveSessionToEvent,
  "sessions.setTicketAccess": sessions.setTicketTypeAccess,
  "sessions.addManager": sessions.addSessionManager,
  "sessions.removeManager": sessions.removeSessionManager,
  // Ambassadors and promo codes
  "ambassadors.saveSettings": ambassadors.saveReferralSettings,
  "ambassadors.setCode": ambassadors.setSellerCode,
  "ambassadors.decideApplication": ambassadors.decideApplication,
  "ambassadors.addPayout": ambassadors.addReferralPayout,
  "ambassadors.deletePayout": ambassadors.deleteReferralPayout,
  "promo.save": ambassadors.savePromoCode,
  "promo.setActive": ambassadors.setPromoActive,
  "promo.delete": ambassadors.deletePromoCode,
  // Paper tickets
  "print.createBatch": print.createPrintBatch,
  "print.updateDesign": print.updatePrintBatchDesign,
  "print.void": print.voidPrintedTickets,
  "print.setBuyer": print.setPrintedTicketBuyer,
  "print.data": print.getPrintData,
  "print.saveTemplate": print.saveTicketTemplate,
  "print.deleteTemplate": print.deleteTicketTemplate,
  "print.uploadImage": print.uploadTicketImage,
  "print.saveSeller": printSales.savePrintSeller,
  "print.deleteSeller": printSales.deletePrintSeller,
  "print.range": printSales.printedRangeAction,
  "print.addCash": printSales.addPrintCash,
  "print.deleteCash": printSales.deletePrintCash,
  "print.settleSeller": printSales.settlePrintSeller,
  "print.sharedStock": printSales.setSharedPrintStock,
  "print.batchOptions": printSales.setPrintBatchOptions,
  // TickLO admin (each action checks is_admin itself)
  "admin.reviewOrg": admin.reviewOrganization,
  "admin.reviewEvent": admin.reviewEvent,
  "admin.setUserSuspended": admin.setUserSuspended,
  "admin.saveUniversity": admin.saveUniversity,
  "admin.deleteUniversity": admin.deleteUniversity,
  "admin.approveUniversity": admin.approveUniversity,
  "admin.mergeUniversity": admin.mergeUniversity,
  "admin.resolveDispute": admin.resolveDispute,
  "admin.cancelEvent": admin.adminCancelEvent,
  "admin.setPlatformAdmin": admin.setPlatformAdmin,
  "admin.setOrgRole": admin.setOrgRole,
  "admin.removeOrgMember": admin.removeOrgMember,
  "admin.saveCampusAmbassador": admin.saveCampusAmbassador,
  "admin.suspendOrg": control.suspendOrganization,
  "admin.restoreOrg": control.restoreOrganization,
  "admin.deleteOrg": control.deleteOrganization,
  "admin.updateOrg": control.updateOrganization,
  "admin.setAccountActive": control.setPaymentAccountActive,
  "admin.setSalesPaused": control.setEventSalesPaused,
  "admin.unpublishEvent": control.unpublishEvent,
  "admin.deleteEvent": control.deleteEvent,
  "admin.approveOrder": control.adminApproveOrder,
  "admin.rejectOrder": control.adminRejectOrder,
  "admin.resendTickets": control.resendTickets,
  "admin.cancelTicket": control.cancelTicket,
  "admin.updateBuyer": control.updateOrderBuyer,
  "admin.markRefunded": control.markOrderRefunded,
  "admin.updateUser": control.updateUserProfile,
  "admin.signOutUser": control.signOutUserEverywhere,
  "admin.passwordReset": control.sendPasswordReset,
  "admin.deleteUser": control.deleteUserAccount,
  "admin.resendEmail": control.resendLoggedEmail,
  "admin.saveSettings": control.saveSiteSettings,
};
