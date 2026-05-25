import { LightningElement, api } from 'lwc';

export default class Audit360KPI extends LightningElement {

    @api kpiNumber;
    @api kpiLabel;
    @api kpiSubject;
    @api color;

    displayNumber = 0;

    connectedCallback() {
      //  this.startCounter();
    }

    // startCounter() {

    //     const target = Number(this.kpiNumber);

    //     const duration = 2000;

    //     const startTime = performance.now();

    //     const animate = (currentTime) => {

    //         const elapsed = currentTime - startTime;

    //         const progress = Math.min(elapsed / duration, 1);

    //         this.displayNumber = Math.floor(progress * target);

    //         if (progress < 1) {
    //             requestAnimationFrame(animate);
    //         }
    //     };

    //     requestAnimationFrame(animate);
    // }
}