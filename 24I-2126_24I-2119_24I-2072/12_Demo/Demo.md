# Live demonstration guide

Start SQL Server and the app using the root README. Use one browser window for Sales, a private window for Finance, and sign in as Workshop Manager for the final step. Test data from previous runs stays in the project. Choose an available chassis each time.

## Inquiry to after-sales service

1. Sign in as **sales** and open **Lead pipeline → New inquiry**. Choose **Capital Studio**, **Honda Civic · Oriel**, **Purchase**, **Website** and **Hot**. Enter a demo customer name, a 13-digit demo CNIC, and a demo phone number. Save and note the lead ID. The list masks the CNIC and phone.
2. Open **Assign consultant**, choose the new inquiry, leave the consultant blank, select Capital Studio and save. The database selects an available consultant in that branch. Open **Update inquiry stage** and set the inquiry to **Contacted**.
3. In **Live inventory**, filter to **Capital Studio**, **Honda Civic · Oriel** and **Available**. Copy a vehicle ID. In **Test drives**, schedule a future time for the lead and that vehicle. Select the new appointment under **Update a test drive** and mark it **Completed**. The inquiry moves to **Negotiation**.
4. In **Bookings → Reserve a vehicle**, choose the inquiry and enter the same vehicle ID. Note the booking ID and balance. Show that the vehicle is **Reserved** in Live inventory and the inquiry is **Booked**.
5. Sign in as **finance**. In **Finance → Record payment and invoice**, select the booking and leave the service job blank. Enter the full balance, choose **Cash**, and enter a unique receipt reference such as `DEMO-CASH-811`. Show the new invoice number and the booking's **Sold** status.
6. Return to **sales**. In **Bookings → Complete or cancel a booking**, choose that booking and select **Delivered**. Show the updated booking and the inquiry stage. Delivery creates a warranty and a first-service reminder.
7. Sign in as **workshop**. In **Workshop → Open after-sales service job**, select the delivered booking. Choose Maintenance, set a future due time, make it Urgent and enter a quote. The system selects a bay based on spare capacity. Show the job and occupied bay.
8. Select **Assign, escalate or complete a job**. Choose the job and Complete it. Show that the job is **Completed** and the bay is available again.

## Approvals, reports and database checks

9. Sign in as **inventory** and request a one-unit parts transfer between branches in **Live inventory**. In **Approvals**, show the **Pending** request. Sign in as **admin** to approve it, then return as inventory to execute it. Compare the branch quantities and open the approval history using the request ID.
10. Still as **admin**, open **MIS reports**. Switch among Sales, Stock, Leads, Finance and Approvals. Open one underlying booking, use the branch filter, then clear it.
11. Open the transaction report. Point out the two SQL Server session IDs, the lock wait and the rejected second booking. Compare the payment output before and after the forced invoice error.
12. Open the views and indexing reports. Explain why the composite index helped a selective lookup, why the broad stock query still scanned many rows, and how the sales view protects private data.
