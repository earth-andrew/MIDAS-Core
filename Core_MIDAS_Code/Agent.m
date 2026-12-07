classdef Agent < handle
    
   properties 
       %agent properties
       id
       location
       matrixLocation
       visX
       visY
       age
       gender
       TOD
       DOB
       trapped
       
       %agent accumulated data
       network
       myIndexInNetwork
       accessCodesPaid
       bestPortfolios
       bestAspirations
       consideredPortfolios
       consideredHistory
       bestFidelity
       bestPortfolioValues
       knowsIncomeLocation
       incomeLayersHistory
       wealth
       incomeHistory
       wealthHistory
       realizedUtility
       training
       diploma
       experience
       scratch;
       overlap
       heardOpening
       expectedProbOpening
       timeProbOpeningUpdated
       currentPlaceAttachment
       currentPAScaler

       %incomeLayersTest
       currentPortfolio
       currentPlan          %(D9) struct array of stages, see makePlan; currentPortfolio = currentPlan(1).layers
       currentAspiration
       currentFidelity
       firstPortfolio
       agentPortfolioHistory
       agentAspirationHistory
       backCastProportion
       personalIncomeHistory
       currentSharedIn
       lastIntendedShareIn
       moveHistory
       effortAccrued %(Step 6b, D11) locations x layers: effort put in this season, per place
       recentLocationsLeft %(Step 6b, M11) rows [location quarterLeft], most recent first

       %agent preferences
       incomeShareFraction
       shareCostThreshold
       knowledgeShareFrac
       pInteract
       pMeetNew
       pAddFitElement
       pChoose
       fDecay
       pGetLayer_informed
       pGetLayer_uninformed
       pRandomLearn
       countRandomLearn
       numBestLocation
       numBestPortfolio
       numRandomLocation
       numRandomPortfolio
       numPeriodsEvaluate
       numPeriodsMemory
       discountRate
       rValue
       aspirationOptimism   %(Step 2) 1 = value an aspiration at the best known place, 0 = the average
       bList
       prospectLoss
       lossCurvature %prospect-theory exponent on losses (NaN: same as on gains, 1 - rValue); see prospectValue
       placeAttachment
       placeAttachmentGrow
       placeAttachmentDecay
       homeValue            %(Step 10) worth of being fully at home, per quarter, in income units (homeValue.m)
       attachmentStarted    %(Step 10) false until updateAttachment has set the starting attachment
       optionLog            %(Step 12, measurement) one row per decision: the options faced (optionStatsFinish)
       lastOptions          %(Step 12, measurement) the last row of optionLog
       decisionLog          %(measurement; logDecisions) one row per decision, classified by regime (logDecision)
       moveLog              %(measurement; logMoves) one row per move: what it was expected to pay (choosePortfolio)
       %(7 Dec 2026; parentSchoolSupport) parents who may pay for schooling (assignParents, schoolCostSplit)
       mother               %the mother (an Agent), [] if none
       father               %the father (an Agent), [] if none
       motherID
       fatherID
       fatherCostShare      %the father's share of school costs (the mother pays the rest)
       parentsWilling       %whether this child's parents will pay for schooling at all
       paidForChildren      %school costs this agent has paid for its children
       schoolPaidByParents  %school costs its parents have paid for this agent
   end
   
   events
      %none at the moment
   end
   
   methods 
       %basic constructor
      function A = Agent(id, location)
         A.id = id;
         A.location = location;
         A.network = [];
         A.TOD = -9999;  %TOD is 'time of death'
         A.DOB = -9999;  %DOB is 'date of birth'
         A.trapped = 0;
      end %  
      
      %as written presently, most agent actions are coded as model
      %subroutines with input agents, as opposed to agent member functions
      
      %since there are no child classes that inherit Agent, there isn't
      %really much of a need, and this structure makes it easier to plug
      %and play different routines
     
   end % methods
   
end % classdef